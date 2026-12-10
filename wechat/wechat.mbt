///|
/// An answer of `wxread` is not as its help says: what is wrong.
pub(all) suberror Unread {
  Unread(String)
}

///|
fn get(json : Json, name : String) -> Json? {
  if json is Object(object) {
    object.get(name)
  } else {
    None
  }
}

///|
fn text_of(json : Json) -> String? {
  if json is String(text) {
    Some(text)
  } else {
    None
  }
}

///|
fn array_of(json : Json) -> Array[Json]? {
  if json is Array(items) {
    Some(items)
  } else {
    None
  }
}

///|
/// The value of `name` in `json` as `read` takes it.
fn[T] take(json : Json, name : String, read : (Json) -> T?) -> T raise Unread {
  guard get(json, name) is Some(value) && read(value) is Some(value) else {
    raise Unread("`wxread` answered no `\{name}` this version reads")
  }
  value
}

///|
/// The text of `name` in `json`; empty for null, or for none.
fn text(json : Json, name : String) -> String {
  get(json, name).bind(text_of).unwrap_or("")
}

///|
/// The list `name` in `json`; empty for null, or for none.
fn list(json : Json, name : String) -> Array[Json] {
  get(json, name).bind(array_of).unwrap_or([])
}

///|
/// A page of an answer: what it lists, and the cursor of the next.
pub struct Page[T] {
  items : Array[T]
  next : String?
}

///|
/// The page of `json`'s list `name`, each of its items as `read` reads it.
fn[T] page(
  json : Json,
  name : String,
  read : (Json) -> T raise Unread,
) -> Page[T] raise Unread {
  let items = take(json, name, array_of)
  {
    items: [
      for item in items => read(item)
    ],
    next: match get(json, "next") {
      Some(String(next)) => Some(next)
      Some(Null) => None
      _ => raise Unread("`wxread` answered no `next` this version reads")
    },
  }
}

///|
/// A chat of WeChat's list with a person or a group, and when its last message
/// was, as a raw line writes a time; empty for none.
pub struct Chat {
  id : String
  name : String
  last : String
}

///|
/// What `wxread chats` answered, without its folders, which hold no message, and
/// the official accounts.
pub fn chats(json : Json) -> Page[Chat] raise Unread {
  let all = page(json, "chats", chat => {
    let read : Chat = {
      id: take(chat, "id", text_of),
      name: text(chat, "display_name"),
      last: text(chat, "last_message_at"),
    }
    (read, text(chat, "kind") == "folder")
  })
  {
    items: [
      for one in all.items if !one.1 && !official(one.0.id) => one.0
    ],
    next: all.next,
  }
}

///|
/// Whether the chat `id` is an official account's: WeChat begins its id so.
pub fn official(id : String) -> Bool {
  id.has_prefix("gh_")
}

///|
/// Whether the member whose account answered `json` is who WeChat calls
/// `sender` in `chat`. With one person, they are whoever that person is not; in
/// a group, the account's directory, which `json` names, is `<their id>_<4
/// characters>`, or their id.
pub fn mine(json : Json, chat : @kith.Chat, sender : String) -> Bool {
  if !chat.group() {
    return sender != chat.id
  }
  let account = text(json, "account")
  account == sender ||
  (account.strip_prefix("\{sender}_") is Some(rest) && rest.length() == 4)
}

///|
/// A file a message carries: the id `wxread` finds it by, the name it was
/// sent under, empty for none, whether it is a voice message's sound, and
/// whether WeChat holds it.
pub struct File {
  id : String
  name : String
  voice : Bool
  present : Bool
}

///|
/// A message of WeChat's: its id, or for one WeChat gave none an id made of
/// what it says, the same every time.
pub struct Message {
  id : String
  files : Array[File]
  priv kind : String
  /// What the message's kind says of it.
  priv said : Json
  priv line : Map[String, Json]
}

///|
/// What `wxread messages` answered.
pub fn messages(json : Json) -> Page[Message] raise Unread {
  page(json, "messages", Message::read)
}

///|
fn Message::read(json : Json) -> Message raise Unread {
  let kind = take(json, "kind", text_of)
  let said = take(json, kind, json => {
    if json is Object(_) {
      Some(json)
    } else {
      None
    }
  })
  let at = take(json, "at", text_of)
  let sender = match take(json, "sender", json => Some(json)) {
    Null => None
    sender => Some((text(sender, "id"), text(sender, "display_name")))
  }
  let id = match take(json, "id", json => Some(json)) {
    String(id) => id
    // Made of nothing that changes with how the account calls people: no
    // name, no field.
    _ => {
      let from = sender.map_or("", sender => sender.0)
      "x" + @ledger.digest([at, kind, from, text(json, "content")].join("\n"))
    }
  }
  // `wxread` finds a file by the id WeChat gave its message.
  let files = if get(json, "id") is Some(String(_)) {
    files(id, kind, said)
  } else {
    []
  }
  let line : Map[String, Json] = {
    "line": "message",
    "id": id,
    "at": at,
    "sender": match sender {
      Some((id, name)) => { "id": id, "name": name }
      None => Json::null()
    },
    "kind": kind,
    "text": words(kind, said),
  }
  // A text's one field is its text.
  if kind != "text" &&
    without_presence(said) is Object(fields) &&
    fields.length() > 0 {
    line["fields"] = Json::object(fields)
  }
  if !files.is_empty() {
    line["files"] = ToJson::to_json(files.map(file => file.id))
  }
  { id, files, kind, said, line, }
}

///|
/// The files a message of `kind` carries: a note's are its items', each with
/// an id of its own, null for one whose place in WeChat is not known.
fn files(id : String, kind : String, said : Json) -> Array[File] {
  let file = (id, kind, said) => {
    id,
    name: if kind == "file" {
      text(said, "name")
    } else {
      ""
    },
    voice: kind == "voice",
    present: get(said, "file_present") is Some(True),
  }
  match kind {
    "image" | "video" | "file" | "sticker" | "voice" => [file(id, kind, said)]
    "note" =>
      list(said, "items")
      .iter()
      .filter_map(item => {
        let kind = text(item, "kind")
        guard get(item, kind) is Some(said) && text(said, "file_id") != "" else {
          None
        }
        // `wxread voice` finds a message's sound, never an item's.
        Some({ ..file(text(said, "file_id"), kind, said), voice: false, })
      })
      .to_array()
    _ => []
  }
}

///|
/// What a person would read of a message of `kind`.
fn words(kind : String, said : Json) -> String {
  let parts = match kind {
    "link" => [text(said, "title"), text(said, "summary")]
    "location" => [text(said, "name"), text(said, "address")]
    "card" =>
      [get(said, "contact").map_or("", who => text(who, "display_name"))]
    "forward" =>
      [
        text(said, "title"),
        ..list(said, "messages").map(one => {
          let sender = get(one, "sender").map_or("", who => {
            text(who, "display_name")
          })
          "\{sender}: \{text(one, "content")}"
        }),
      ]
    "note" =>
      list(said, "items").map(item => {
        let kind = text(item, "kind")
        get(item, kind).map_or("", said => words(kind, said))
      })
    "transfer" | "red_packet" => [text(said, "memo")]
    "file" => [text(said, "name")]
    "voice" => [text(said, "transcription")]
    // An image's, a video's and a sticker's fields say nothing of it to a
    // person, and have no `text`.
    _ => [text(said, "text")]
  }
  parts.filter(part => part != "").join("\n")
}

///|
/// `json` without what `wxread` says of this Mac rather than of the message:
/// whether WeChat holds a file here now.
fn without_presence(json : Json) -> Json {
  match json {
    Object(fields) => {
      let kept = Map([])
      for name, value in fields {
        if name != "file_present" && name != "thumbnail_present" {
          kept[name] = without_presence(value)
        }
      }
      Json::object(kept)
    }
    Array(items) => Json::array(items.map(without_presence))
    json => json
  }
}

///|
/// The message as it is answered to be judged.
pub fn Message::glimpse(self : Message) -> @core.Glimpse {
  let line = Json::object(self.line)
  {
    at: text(line, "at"),
    sender: get(line, "sender").map_or("", sender => text(sender, "name")),
    kind: self.kind,
    text: text(line, "text"),
  }
}

///|
/// The raw lines the message adds to a chat that holds `held`, its files'
/// aside. WeChat rewrites a recalled message into a notice in its place: of
/// one that is held, that is a line saying so, and the message stays.
pub fn Message::lines(
  self : Message,
  held : Map[String, @ledger.Message],
) -> Array[Map[String, Json]] {
  let lines = []
  if self.kind == "recall" {
    for id in [self.id, text(self.said, "recalled")] {
      // A notice that was never held as the message it replaced is itself no
      // message taken back.
      if held.get(id) is Some(message) && message.kind != "recall" {
        lines.push(@ledger.raw_line("recalled", id, Map([])))
      }
    }
  }
  match held.get(self.id) {
    None => lines.push(self.line)
    // WeChat wrote the words down after the message was collected.
    Some(message) =>
      if self.kind == "voice" &&
        !message.has_words() &&
        words(self.kind, self.said) is words &&
        words != "" {
        lines.push(
          @ledger.raw_line("transcript", self.id, {
            "text": words,
            "by": "WeChat",
          }),
        )
      }
  }
  lines
}

///|
/// What `wxread doctor` found wrong, each with its fix, and the accounts
/// logged in on this Mac.
pub fn doctor(
  json : Json,
) -> (Array[@core.Finding], Array[String]) raise Unread {
  let findings = [
    for finding in take(json, "findings", array_of) => {
      let found : @core.Finding = {
        finding: "wxread: \{text(finding, "problem")}",
        fix: text(finding, "fix"),
      }
      found
    }
  ]
  (findings, list(json, "accounts").map(account => text(account, "id")))
}

///|
/// The content type `wxread` gives an image WeChat for Mac 4 keeps in its own
/// format: `wxgf`, then an HEVC stream no viewer opens alone.
pub const WXGF : String = "image/wxgf"

///|
/// The HEVC stream a `wxgf` image holds, Annex B from its first VPS
/// (`00 00 00 01 40 01`) to the end; none when the bytes are not `wxgf` or hold
/// no VPS.
pub fn hevc_of(wxgf : Bytes) -> BytesView? {
  guard wxgf is [.. b"wxgf", ..] else { None }
  let vps : Bytes = b"\x00\x00\x00\x01\x40\x01"
  for at in 4..<(wxgf.length() - vps.length() + 1) {
    if wxgf[at:at + vps.length()] == vps[:] {
      return Some(wxgf[at:])
    }
  }
  None
}
