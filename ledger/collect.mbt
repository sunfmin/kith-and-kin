///|
/// A chat a member registered, and the days of it they agreed to.
pub struct Registered {
  chat : @kith.Chat
  from : @kith.Date
  until : @kith.Date?
}

///|
/// The chats registered in the ledger.
pub fn Ledger::registered(self : Ledger) -> Array[Registered] {
  [
    for entry in self.entries if entry.record.head
    is Collect(chat~, from~, until~) => { chat, from, until, }
  ]
}

///|
/// The chat as the ledger's raw files hold it; with no line when they hold
/// none.
pub fn Ledger::held(self : Ledger, chat : @kith.Chat) -> Collected {
  match self.chats.iter().find_first(held => held.chat == chat) {
    Some(held) => held
    None => collect(chat, [], [])
  }
}

///|
/// A time to read of a chat: its first second, and the one it stops before;
/// up to the newest message when there is none. Each as a raw line writes a
/// time, so that they compare as text.
#derive(Eq, Debug)
pub(all) struct Span {
  from : String
  to : String?
}

///|
/// The part of the span within `self`; `None` for none.
fn Span::within(self : Span, from : String, to : String?) -> Span? {
  let from = if from.lexical_compare(self.from) < 0 { self.from } else { from }
  let to = match (to, self.to) {
    (Some(a), Some(b)) => Some(if a.lexical_compare(b) < 0 { a } else { b })
    (a, None) => a
    (None, b) => b
  }
  if to is Some(to) && to.lexical_compare(from) <= 0 {
    None
  } else {
    Some({ from, to, })
  }
}

///|
/// What to read of the chat, in order, when its member registered `agreed`:
/// first each earlier day with a message whose file is not kept yet, then
/// everything from `again` days before the newest message held, or, with
/// none given, from the first. Nothing outside `agreed`.
pub fn Collected::spans(
  self : Collected,
  agreed : Span,
  again : Int32?,
) -> Array[Span] {
  let start = (day : @kith.Date) => "\{day}T00:00:00Z"
  let days = self.messages.iter().map(message => message.day())
  let from = match (days.maximum(), again) {
    (Some(newest), Some(again)) => start(newest.plus(-again))
    _ => agreed.from
  }
  let lacking = [
    for message in self.messages if message.lacks() &&
    message.at.lexical_compare(from) < 0 => message.day()
  ]
  lacking.sort()
  lacking.dedup()
  [
    ..lacking
    .iter()
    .filter_map(day => {
      let next = start(day.plus(1))
      let to = if next.lexical_compare(from) < 0 { next } else { from }
      agreed.within(start(day), Some(to))
    }),
    ..agreed.within(from, None).iter(),
  ]
}

///|
/// A raw line of the message `of`, before it has its `seq`: `kind` is its
/// `line`, `rest` its other keys.
pub fn raw_line(
  kind : String,
  of_ : String,
  rest : Map[String, Json],
) -> Map[String, Json] {
  let line = Map([("line", Json::string(kind)), ("of", Json::string(of_))])
  for key, value in rest {
    line[key] = value
  }
  line
}

///|
/// What adding lines leaves of a chat: the files to write, in this order, each
/// a whole text, so that a kill between two leaves a chat with no gap; and how
/// many lines were new.
pub struct Added {
  files : Array[Text]
  lines : Int32
}

///|
/// Adds `lines`, each without its `seq`, to the chat whose raw files are
/// `files`. One that is there already adds nothing: a message by its id, a
/// message's file, its recall, a transcript by its words and who wrote it. Nor
/// does one of a message the chat does not hold.
pub fn add(
  files : Array[Text],
  chat : @kith.Chat,
  lines : Array[Map[String, Json]],
) -> Result[Added, Array[@core.Fault]] {
  let ledger = Ledger::read(files)
  guard ledger.unread.is_empty() else { Err([..ledger.unread]) }
  let held = ledger.held(chat)
  let messages = held.by_id()
  let texts = Map::from_array(files)
  let out : Array[Text] = []
  let mut seq = held.last
  for line in lines {
    let whole = Map([("seq", Json::number((seq + 1).to_double()))])
    for key, value in line {
      whole[key] = value
    }
    let text = Json::object(whole).stringify()
    let (_, event) = read_raw(text) catch {
      NotRaw(why) =>
        return Err([
          {
            code: WxreadFailed,
            message: "`\{chat}` has a message the raw files cannot hold: \{why}",
            fix: "upgrade `wxread` and `\{@core.binary}`, then run this again",
            at: None,
          },
        ])
    }
    let after = match event {
      Message(message) =>
        if messages.contains(message.id) {
          None
        } else {
          Some(message)
        }
      File(of_~, file~, kept) =>
        messages
        .get(of_)
        .filter(message => message.lacks(file~))
        .map(message => message.keeps(file, kept))
      Transcript(of_~, said) =>
        messages
        .get(of_)
        .filter(message => !message.transcripts.contains(said))
        .map(message => {
          ..message,
          transcripts: FixedArray::from_array([..message.transcripts, said]),
        })
      Recalled(of_~) =>
        messages
        .get(of_)
        .filter(message => !message.recalled)
        .map(message => { ..message, recalled: true, })
    }
    guard after is Some(message) else { continue }
    seq += 1
    messages[message.id] = message
    let path = "\{raw_path(chat)}/\{message.at[:7]}.jsonl"
    let grown = texts.get_or_default(path, "") + text + "\n"
    texts[path] = grown
    // A line of another month ends the file before it: the lines of each file
    // written are all the chat's up to its last.
    if out.last() is Some((last, _)) && last == path {
      out[out.length() - 1] = (path, grown)
    } else {
      out.push((path, grown))
    }
  }
  Ok({ files: out, lines: seq - held.last, })
}

///|
/// `pending`: the lines after the last reviewed of each chat, or of `only`
/// one, by `seq`, each as its message, at most `limit` lines in all.
pub fn Ledger::pending(
  self : Ledger,
  only : @kith.Chat?,
  limit : Int32,
) -> @core.Answer {
  let found : Array[@core.Pending] = []
  let mut room = limit
  let mut left = 0
  let chats = [
    for chat in self.chats if only is None || only == Some(chat.chat) => chat
  ]
  chats.sort_by_key(chat => chat.chat)
  for chat in chats {
    let reviewed = self.reviewed(chat.chat)
    let lines = [ for line in chat.lines if line.seq > reviewed => line ]
    let page = lines.iter().take(room).to_array()
    room -= page.length()
    left += lines.length() - page.length()
    guard page.last() is Some(last) else { continue }
    let messages = chat.by_id()
    let seen : Map[String, @core.Heard] = Map([])
    for line in page {
      if messages.get(line.of_) is Some(message) {
        seen[line.of_] = message.heard(chat.chat)
      }
    }
    found.push({
      chat: "\{chat.chat}",
      reviewed,
      seq: last.seq,
      messages: FixedArray::from_iter(seen.values()),
    })
  }
  Pending(FixedArray::from_array(found), left~)
}

///|
/// The messages `wanted` takes of the chats `by` collects, the newest first.
fn Ledger::own(
  self : Ledger,
  by : @kith.Id,
  wanted : (Message) -> Bool,
) -> FixedArray[@core.Heard] {
  let found = []
  for chat in self.chats {
    guard chat.chat.by == by else { continue }
    for message in chat.messages {
      if wanted(message) {
        found.push(message.heard(chat.chat))
      }
    }
  }
  newest_first(found)
  FixedArray::from_array(found)
}

///|
/// `untranscribed`: the voice messages with no words, of the chats `by`
/// collects.
pub fn Ledger::untranscribed(self : Ledger, by : @kith.Id) -> @core.Answer {
  Untranscribed(
    self.own(by, message => message.kind == "voice" && !message.has_words()),
  )
}

///|
/// `missing`: the messages of the chats `by` collects whose file WeChat did
/// not hold, and those whose file is too large for git and in no store yet.
/// `here` are the files of `media` on this machine.
pub fn Ledger::missing(
  self : Ledger,
  by : @kith.Id,
  here~ : Array[String],
) -> @core.Answer {
  let limit = self.git_limit()
  let stored = self.store() is Some(_)
  let here = Map::from_iter(here.iter().map(path => (path, ())))
  Missing(
    missing={
      messages: self.own(by, message => message.lacks()),
      fix: "open the message in WeChat on this Mac, which downloads its file (play a voice message), then run `\{@core.binary} fetch`",
    },
    waiting={
      messages: self.own(by, message => {
        message.files.any(carried => {
          carried.kept.value is Some(file) &&
          !fits_git(file.size.to_int64(), limit) &&
          (!stored || here.contains(media_path(file.sha256)))
        })
      }),
      fix: if stored {
        "run `\{@core.binary} offload`"
      } else {
        "add a `store` to `\{config_path}` (`\{@core.binary} help \{@core.format_topic}`), then run `\{@core.binary} offload`"
      },
    },
  )
}

///|
/// Where the store of `ledger.kith` is: the address the ledger's paths follow,
/// and its region.
pub struct Store {
  address : String
  region : String
}

///|
/// The store `ledger.kith` configures; none without one.
pub fn Ledger::store(self : Ledger) -> Store? {
  guard self.entries.iter().find_first(entry => entry.record.head is Store)
    is Some({ record, .. }) &&
    (
      record.values("endpoint"),
      record.values("region"),
      record.values("bucket"),
    )
    is ([endpoint, ..], [region, ..], [bucket, ..]) else {
    None
  }

  // The bucket is in the host already, for a store that wants it there.
  let parts = if endpoint.has_prefix("https://\{bucket}.") {
    [endpoint]
  } else {
    [endpoint, bucket]
  }
  let address = [..parts, ..record.values("prefix")]
    .map(part => part.trim_end(chars="/"))
    .join("/")
  Some({ address, region, })
}

///|
/// The path of the file of these bytes, in the ledger and in its store.
pub fn media_path(sha256 : String) -> String {
  "media/\{sha256[:2]}/\{sha256}"
}
