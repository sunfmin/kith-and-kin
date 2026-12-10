///|
/// What a file of the ledger holds, by its path from the ledger's root.
#derive(Eq, Debug)
pub enum Place {
  Config
  /// The profile of a member, with the chats they collect, or of a person, a
  /// company or a deal.
  Profile(@kith.Kind, @kith.Id)
  /// A month, `YYYY-MM`, of the records one member writes.
  Journal(String, @kith.Id)
  /// A month of a chat's raw lines.
  Raw(@kith.Chat, String)
  /// The bytes of a message's file.
  Media
  /// A page of the wiki, Markdown an agent writes of what chats taught.
  Wiki
}

///|
/// The file that marks a ledger's root.
pub let config_path : String = "ledger.kith"

///|
/// The directories a ledger's files are in, its root aside.
pub let directories : Array[String] = [
  ..profiles.map(directory),
  "journal",
  "raw",
  "media",
  wiki,
]

///|
/// The directory of the wiki's pages.
pub let wiki : String = "wiki"

///|
/// The directory of the profiles of `kind`.
fn directory(kind : @kith.Kind) -> String {
  match kind {
    Member => "members"
    Person => "people"
    Company => "companies"
    _ => "deals"
  }
}

///|
/// The kinds that are profiles.
let profiles : Array[@kith.Kind] = [Member, Person, Company, Deal]

///|
/// What the ledger keeps at `path`; `None` when it is none of its files.
pub fn Place::of(path : String) -> Place? {
  fn id(file : StringView) {
    file.strip_suffix(".kith").bind(@kith.Id::parse)
  }

  fn month(text : String) {
    @kith.Date::parse("\{text}-01").map(_ => text)
  }

  match path.split("/").to_array() {
    [file] if file == config_path => Some(Config)
    [dir, file] if dir == wiki && page(file) => Some(Wiki)
    [dir, file] =>
      match profiles.search_by(kind => dir == directory(kind)) {
        Some(at) => id(file).map(id => Profile(profiles[at], id))
        None => None
      }
    ["journal", y, m, file] =>
      match (month("\{y}-\{m}"), id(file)) {
        (Some(month), Some(id)) => Some(Journal(month, id))
        _ => None
      }
    ["raw", channel, by, chat, file] =>
      match
        (
          @kith.Chat::new(channel, by, chat),
          file.strip_suffix(".jsonl").bind(text => month(text.to_owned())),
        ) {
        (Some(chat), Some(month)) => Some(Raw(chat, month))
        _ => None
      }
    ["media", two, sha] if sha.has_prefix(two) && two.length() == 2 && hash(sha) =>
      Some(Media)
    _ => None
  }
}

///|
/// Whether `text` is a SHA-256 in lowercase hexadecimal.
fn hash(text : StringView) -> Bool {
  text.length() == 64 && text.all(c => c is ('0'..<='9' | 'a'..<='f'))
}

///|
/// The path of the profile of `kind` named `id`.
fn profile_path(kind : @kith.Kind, id : @kith.Id) -> String {
  "\{directory(kind)}/\{id}.kith"
}

///|
/// The path of the file that holds a record with this header, written by the
/// member `by`; a header that names its writer overrules it.
fn home(head : @kith.Head, by : @kith.Id) -> String {
  fn journal(on : @kith.Date, by : @kith.Id) {
    "journal/\{on.month_text().replace(old="-", new="/")}/\{by}.kith"
  }

  match head {
    Ledger | Field(..) | Store => config_path
    Member(id) | Person(id) | Company(id) | Deal(id) =>
      profile_path(head.kind(), id)
    Collect(chat~, ..) | Aside(chat~, ..) => profile_path(Member, chat.by)
    Talk(on~, by~, ..)
    | Fact(on~, by~, ..)
    | Stage(on~, by~, ..)
    | Set(on~, by~, ..)
    | Reviewed(on~, by~, ..) => journal(on, by)
    Promise(on~, ..) | Done(on~, ..) | Drop(on~, ..) => journal(on, by)
  }
}

///|
/// The path of the directory that holds a chat's raw files.
pub fn raw_path(chat : @kith.Chat) -> String {
  "raw/\{chat.channel}/\{chat.by}/\{chat.id}"
}

///|
/// Whether `file` names a page of the wiki: Markdown, not hidden.
fn page(file : StringView) -> Bool {
  file.strip_suffix(".md") is Some(name) && name != "" && !name.has_prefix(".")
}
