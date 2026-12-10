///|
/// The kinds of record, each a word of the syntax. Everything the manual and
/// a fault say of a kind is here, once.
#derive(Eq, Debug)
pub(all) enum Kind {
  Ledger
  Field
  Store
  Member
  Person
  Company
  Deal
  Collect
  Aside
  Talk
  Fact
  Promise
  Done
  Drop
  Stage
  Set
  Reviewed
}

///|
/// Every kind, in the order the manual lists them.
pub fn Kind::all() -> Array[Kind] {
  [
    Ledger,
    Field,
    Store,
    Member,
    Person,
    Company,
    Deal,
    Collect,
    Aside,
    Talk,
    Fact,
    Promise,
    Done,
    Drop,
    Stage,
    Set,
    Reviewed,
  ]
}

///|
/// The kind `word` names, of those a ledger may declare fields of.
pub fn Kind::described(word : StringView) -> Kind? {
  let all : Array[Kind] = [Person, Company, Deal]
  all.iter().find_first(kind => word == kind.word())
}

///|
/// The header of a record of this kind, its optional part in brackets.
pub fn Kind::form(self : Kind) -> String {
  match self {
    Ledger => "ledger"
    Field => "field <person, company or deal> <name>"
    Store => "store"
    Member => "member <id>"
    Person => "person <id>"
    Company => "company <id>"
    Deal => "deal <id>"
    Collect => "collect <channel> <chat> by <member> from <date> [until <date>]"
    Aside => "aside <channel> <chat> by <member> [until <date>]"
    Talk => "<date> talk <person> by <member>"
    Fact => "<date> fact <person or company> by <member>"
    Promise => "<date> promise <promise> <from> -> <to> [due <date or time>]"
    Done => "<date> done <promise>"
    Drop => "<date> drop <promise>"
    Stage => "<date> stage <deal> <stage> by <member>"
    Set => "<date> set <person, company or deal> <field> by <member>"
    Reviewed => "<date> reviewed <channel>:<member>/<chat> to <seq> by <member>"
  }
}

///|
/// The word of the syntax that names the kind.
pub fn Kind::word(self : Kind) -> String {
  match self {
    Ledger => "ledger"
    Field => "field"
    Store => "store"
    Member => "member"
    Person => "person"
    Company => "company"
    Deal => "deal"
    Collect => "collect"
    Aside => "aside"
    Talk => "talk"
    Fact => "fact"
    Promise => "promise"
    Done => "done"
    Drop => "drop"
    Stage => "stage"
    Set => "set"
    Reviewed => "reviewed"
  }
}

///|
/// What a record of this kind says.
pub fn Kind::says(self : Kind) -> String {
  match self {
    Ledger => "How this ledger is kept."
    Field =>
      "Something this ledger wants known of every person, company or deal, by a name of one word with no `=`. The order they are declared in is the order `show` asks for them."
    Store =>
      "The S3-compatible store that keeps every message's file, in place of git. Never a credential."
    Member => "One of the team, who writes the ledger."
    Person => "Someone the team knows."
    Company => "A company the team knows."
    Deal => "Business the team hopes to do, which moves through the stages."
    Collect =>
      "A chat whose messages go into the raw files, whole, from a day on and, with `until`, to a last day."
    Aside =>
      "A chat that is not registered, not to be read or suggested: for good or, with `until`, through that day."
    Talk => "What a conversation with a person came to."
    Fact => "A thing worth remembering of a person or a company."
    Promise =>
      "Who promised whom, a member or a person each, and, with `due`, by when."
    Done => "The promise was kept."
    Drop => "The promise no longer holds."
    Stage => "The deal moved to the stage."
    Set =>
      "The declared field has the value, or the values, on lines `= <value>`, in place of those it had."
    Reviewed =>
      "The chat was read up to the line `seq` of its raw files, whether or not anything was worth a record."
  }
}

///|
/// What a field's value may be.
#derive(Eq, Debug)
priv enum Value {
  Words
  Email
  Phone
  IdOf
  ChatId
  MiB
  Endpoint
  Key
  Word
  Yes
}

///|
/// A field of a kind of record: its name, how many it takes, its help.
#derive(Eq, Debug)
pub struct Field {
  name : String
  required : Bool
  many : Bool
  help : String
  priv value : Value
}

///|
/// The fields a record of this kind takes, in the order the manual lists
/// them; none for a kind whose lines are text, quotations and sources.
pub fn Kind::fields(self : Kind) -> Array[Field] {
  match self {
    Ledger =>
      [
        field(
          "stage",
          Word,
          "A stage of a deal, one word; each stage a field, in their order.",
          required=true,
          many=true,
        ),
        field(
          "git-limit",
          MiB,
          "The size over which a message's file does not go into git, such as `50 MiB`.",
        ),
        field(
          "suggest",
          Yes,
          "`yes` to have the agent suggest chats to register: the latest messages of a member's other chats are then read, by `kith-and-kin glance`, to judge, and never stored. Without it, none is.",
        ),
      ]
    Field =>
      [
        field(
          "purpose",
          Words,
          "What it is for, as whoever asks for it should know.",
          required=true,
        ),
        field(
          "value",
          Words,
          "A value it may take, each a line; any value unless given.",
          many=true,
        ),
        field("many", Yes, "`yes` when it may have several values at once."),
        field(
          "quoted",
          Yes,
          "`yes` when a value needs a quotation of the message that gave it.",
        ),
      ]
    Store =>
      [
        field(
          "endpoint",
          Endpoint,
          "The store's `https://` address; with the bucket first in its host, `https://<bucket>.…`, for a store that wants it there.",
          required=true,
        ),
        field("region", Word, "Its region.", required=true),
        field("bucket", Key, "The bucket.", required=true),
        field(
          "prefix",
          Key,
          "The directory of the bucket the ledger's `media` is in; its top unless given.",
        ),
      ]
    Member =>
      [
        name_field,
        field(
          "email",
          Email,
          "The git email they commit with, which says who runs the tool; one for each they use.",
          required=true,
          many=true,
        ),
      ]
    Person =>
      [
        name_field,
        field("company", IdOf, "The id of the company they are of."),
        field(
          "wechat",
          ChatId,
          "Their WeChat id. It only identifies them: `collect` says which chats are collected.",
          many=true,
        ),
        field("phone", Phone, "A phone number of theirs.", many=true),
        field("email", Email, "An email address of theirs.", many=true),
      ]
    Company => [name_field]
    Deal =>
      [
        name_field,
        field("company", IdOf, "The id of the company it is with."),
        field("person", IdOf, "The id of a person in it.", many=true),
      ]
    _ => []
  }
}

///|
fn field(
  name : String,
  value : Value,
  help : String,
  required~ : Bool = false,
  many~ : Bool = false,
) -> Field {
  { name, required, many, help, value, }
}

///|
let name_field : Field = field(
  "name",
  Words,
  "The name people say.",
  required=true,
)

///|
/// Why `value` cannot be this field's, as what it must be; `None` when it
/// can.
fn Field::refuses(self : Field, value : String) -> String? {
  let word = !value.any(c => c.is_whitespace())
  let (fits, what) = match self.value {
    Words => (true, "")
    Email => (word && value.contains("@"), "an email address")
    Phone =>
      (
        value is ['+' | '0'..<='9', .. rest] &&
        rest.all(c => c is ('0'..<='9' | '-')) &&
        value.length() <= name_limit,
        "a phone number: digits, `-` between them, `+` first for a country's code",
      )
    IdOf => (Id::parse(value) is Some(_), id_is)
    ChatId => (foreign(value), chat_is)
    MiB => (mib(value) is Some(_), "a whole number of MiB, such as `50 MiB`")
    Endpoint =>
      (
        word && value.has_prefix("https://") && !value.contains("@"),
        "an `https://` address, with no user or password",
      )
    Key =>
      (
        value.trim_end(chars="/").split("/").all(part => foreign(part)),
        "letters, digits, `_`, `-` and `.`, in parts joined by `/`",
      )
    Word => (word, "one word")
    Yes => (value == "yes", "`yes`, or delete the line")
  }
  if fits {
    None
  } else {
    Some(what)
  }
}

///|
/// The size `value` writes, in MiB, as `git-limit` does: at least 1.
pub fn mib(value : StringView) -> Int32? {
  guard value.strip_suffix(" MiB") is Some(number) &&
    digits(number) is Some(size) &&
    size >= 1 else {
    None
  }
  Some(size)
}

///|
let id_is : String = "an id: lowercase letters, digits and `-`, starting with a letter or digit"

///|
let chat_is : String = "the channel's own id: letters, digits, `_`, `-`, `.` and `@`"
