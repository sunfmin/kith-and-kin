///|
/// The page that says which chats the wiki holds, and up to which line.
pub let wiki_index : String = "wiki/INDEX.md"

///|
/// The help topic that says how to write the wiki.
pub let wiki_topic : String = "wiki"

///|
/// How many messages, from `wiki_senders` senders, make a chat no page holds
/// yet worth some.
pub let wiki_messages : Int32 = 100

///|
/// How many senders, of `wiki_messages` messages, make a chat no page holds
/// yet worth some.
pub let wiki_senders : Int32 = 5

///|
/// How many locations and files shared make a chat no page holds yet worth
/// some, whatever its messages.
pub let wiki_shared : Int32 = 5

///|
/// The words of a line that may name a chat or a message: the longest runs of
/// what a `source` may hold, a `.` or `:` that ends a sentence taken off.
fn words(line : StringView) -> Array[String] {
  let found = []
  let word = StringBuilder()
  let flush = () => {
    let text = word.to_string()
    word.reset()
    let mut end = text.length()
    while end > 0 && text[end - 1] is ('.' | ':') {
      end -= 1
    }
    if end > 0 {
      found.push(text[:end].to_owned())
    }
  }
  for c in line {
    if c
      is ('a'..<='z'
      | 'A'..<='Z'
      | '0'..<='9'
      | '_'
      | '-'
      | '.'
      | '@'
      | ':'
      | '/') {
      word.write_char(c)
    } else {
      flush()
    }
  }
  flush()
  found
}

///|
/// Each line of the pages, from 1, with the path of its page.
fn Ledger::page_lines(self : Ledger) -> Array[(String, Int32, String)] {
  let lines = []
  for page in self.pages {
    let (path, text) = page
    for i, line in text.split("\n").to_array() {
      lines.push((path, i + 1, line.to_owned()))
    }
  }
  lines
}

///|
/// What `wiki/INDEX.md` says the pages hold of each chat it names: the `seq`
/// its line gives, 0 for none.
fn Ledger::indexed(self : Ledger) -> Map[@kith.Chat, Int32] {
  let indexed : Map[@kith.Chat, Int32] = Map([])
  for page in self.pages {
    guard page.0 == wiki_index else { continue }
    for line in page.1.split("\n") {
      let words = words(line)
      let mut seq = 0
      for i, word in words {
        if word == "seq" &&
          words.get(i + 1) is Some(number) &&
          number != "" &&
          number.length() <= 9 &&
          number.iter().all(c => c is ('0'..<='9')) {
          seq = number.fold(init=0, (n, c) => {
            n * 10 + (c.to_int() - '0'.to_int())
          })
          break
        }
      }
      for word in words {
        if @kith.Chat::parse(word) is Some(chat) {
          if !(indexed.get(chat) is Some(more) && more >= seq) {
            indexed[chat] = seq
          }
        }
      }
    }
  }
  indexed
}

///|
/// What the wiki pages would take of `chat`, as an opportunity counts it.
fn Collected::tally(self : Collected, indexed : Int32) -> @core.Tally {
  let senders : Map[String, Unit] = Map([])
  let mut locations = 0
  let mut files = 0
  for message in self.messages {
    if message.sender != "" {
      senders[message.sender] = ()
    }
    match message.kind {
      "location" => locations += 1
      "file" => files += 1
      _ => ()
    }
  }
  {
    messages: self.messages.length(),
    senders: senders.length(),
    locations,
    files,
    latest_seq: self.last,
    indexed_seq: indexed,
  }
}

///|
/// The chats `wanted` takes that are worth wiki pages: one `wiki/INDEX.md`
/// names whose raw files grew past the `seq` it gives, to update; one it does
/// not name that is large enough, to create.
pub fn Ledger::wiki(
  self : Ledger,
  wanted : (@kith.Chat) -> Bool,
) -> FixedArray[@core.Opportunity] {
  let indexed = self.indexed()
  let chats = [ for chat in self.chats if wanted(chat.chat) => chat ]
  chats.sort_by_key(chat => chat.chat)
  let found = []
  for chat in chats {
    let held = indexed.get(chat.chat)
    let stats = chat.tally(held.unwrap_or(0))
    let opportunity = (kind, why) => {
      let opportunity : @core.Opportunity = {
        chat: "\{chat.chat}",
        kind,
        stats,
        why,
        next: "\{@core.binary} help \{wiki_topic}",
      }
      found.push(opportunity)
    }
    match held {
      Some(seq) if stats.latest_seq > seq =>
        opportunity(
          "update",
          "`\{wiki_index}` holds it to seq \{seq}, and its raw files go on to \{stats.latest_seq}",
        )
      Some(_) => ()
      None if (stats.messages >= wiki_messages && stats.senders >= wiki_senders) ||
        stats.locations + stats.files >= wiki_shared =>
        opportunity(
          "create",
          "\{stats.messages} messages from \{stats.senders} senders, \{stats.locations} locations and \{stats.files} files shared, and `\{wiki_index}` names it nowhere",
        )
      None => ()
    }
  }
  FixedArray::from_array(found)
}

///|
/// Rule 3, of the wiki: a `source` a page cites is a message of the raw files.
fn Ledger::check_wiki(self : Ledger, faults : Array[@core.Fault]) -> Unit {
  guard !self.pages.is_empty() else { () }
  let messages : Map[String, Unit] = Map([])
  for chat in self.chats {
    for message in chat.messages {
      messages["\{chat.chat}/\{message.id}"] = ()
    }
  }
  for line in self.page_lines() {
    let (path, number, text) = line
    for word in words(text) {
      guard @kith.Source::parse(word) is Some(source) &&
        !messages.contains("\{source}") else {
        continue
      }
      faults.push(
        fault(
          NoSource,
          path,
          number,
          "no message of the raw files is `\{source}`",
          "cite the message by the `source` that `\{@core.binary} search <its words>` answers",
          also=raw_path(source.chat),
        ),
      )
    }
  }
}

///|
/// The lines of the wiki's pages that hold `wanted`, lowercase, in the order
/// of their pages and lines.
fn Ledger::wiki_lines(self : Ledger, wanted : String) -> Array[@core.Paged] {
  [
    for line in self.page_lines() if line.2.to_lower().contains(wanted) => {
      let paged : @core.Paged = { file: line.0, line: line.1, text: line.2, }
      paged
    }
  ]
}
