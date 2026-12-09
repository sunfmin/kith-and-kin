///|
/// What names a member, a person, a company or a deal, and its file:
/// lowercase ASCII letters, digits and `-`, so it is the same file on a disk
/// that ignores case.
#derive(Eq, Compare, Hash, Debug)
pub struct Id {
  text : String
}

///|
/// The longest an id, or a chat's or a message's, may be.
pub let name_limit : Int32 = 64

///|
/// The id `text` is; `None` when it cannot be one.
pub fn Id::parse(text : StringView) -> Id? {
  guard text is ['a'..<='z' | '0'..<='9', ..] &&
    text.length() <= name_limit &&
    text.all(c => c is ('a'..<='z' | '0'..<='9' | '-')) else {
    None
  }
  Some({ text: text.to_owned(), })
}

///|
pub impl Show for Id with fn to_string(self) {
  self.text
}

///|
/// What names a promise: `P`, then lowercase ASCII letters and digits.
#derive(Eq, Compare, Hash, Debug)
pub struct PromiseId {
  text : String
}

///|
/// The promise id `text` is; `None` when it cannot be one.
pub fn PromiseId::parse(text : StringView) -> PromiseId? {
  guard text is ['P', .. rest] &&
    rest.length() >= 1 &&
    rest.length() < name_limit &&
    rest.all(c => c is ('a'..<='z' | '0'..<='9')) else {
    None
  }
  Some({ text: text.to_owned(), })
}

///|
pub impl Show for PromiseId with fn to_string(self) {
  self.text
}

///|
/// Whether `text` can be a channel's own id of a chat or a message: one path
/// component, never hidden.
fn foreign(text : StringView) -> Bool {
  text is ['a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_', ..] &&
  text.length() <= name_limit &&
  text.all(c => {
    c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '-' | '.' | '@')
  })
}

///|
/// A chat of a channel as one member collects it: where its raw files are.
/// Printed `<channel>:<member>/<chat>`.
#derive(Eq, Compare, Hash, Debug)
pub struct Chat {
  channel : String
  by : Id
  id : String
}

///|
/// The chat of these parts; `None` when one of them cannot be.
pub fn Chat::new(
  channel : StringView,
  by : StringView,
  id : StringView,
) -> Chat? {
  guard channel is ['a'..<='z', ..] &&
    channel.length() <= name_limit &&
    channel.all(c => c is ('a'..<='z' | '0'..<='9')) &&
    Id::parse(by) is Some(by) &&
    foreign(id) else {
    None
  }
  Some({ channel: channel.to_owned(), by, id: id.to_owned(), })
}

///|
/// The chat `text` names, as it is printed.
pub fn Chat::parse(text : StringView) -> Chat? {
  guard text.split_once(":") is Some((channel, rest)) &&
    rest.split_once("/") is Some((by, id)) else {
    None
  }
  Chat::new(channel, by, id)
}

///|
pub impl Show for Chat with fn to_string(self) {
  "\{self.channel}:\{self.by}/\{self.id}"
}

///|
/// Whether the chat is a group's: WeChat ends a group's id so.
pub fn Chat::group(self : Chat) -> Bool {
  self.id.has_suffix("@chatroom")
}

///|
/// A message of a chat, as a `source` names it:
/// `<channel>:<member>/<chat>/<message>`.
#derive(Eq, Compare, Hash, Debug)
pub struct Source {
  chat : Chat
  message : String
}

///|
/// The message `text` names, as it is printed.
pub fn Source::parse(text : StringView) -> Source? {
  guard text.rev_split_once("/") is Some((chat, message)) &&
    Chat::parse(chat) is Some(chat) &&
    foreign(message) else {
    None
  }
  Some({ chat, message: message.to_owned(), })
}

///|
pub impl Show for Source with fn to_string(self) {
  "\{self.chat}/\{self.message}"
}
