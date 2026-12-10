///|
/// A record and where it is: its file and its header's line.
#derive(Debug)
pub struct Entry {
  path : String
  line : Int32
  record : @kith.Record
  /// The member whose journal it is in; none outside the journal.
  writer : @kith.Id?
}

///|
/// A ledger read: every record, chat and wiki page of its files, and the faults
/// that reading found (rule 1's, and those of the raw files' lines).
pub struct Ledger {
  entries : FixedArray[Entry]
  chats : FixedArray[Collected]
  /// The wiki's pages, in the order of their paths.
  pages : FixedArray[Text]
  unread : FixedArray[@core.Fault]
}

///|
/// A file: its path from the ledger's root, and its text.
pub type Text = (String, String)

///|
/// A fault at a line of a file.
fn fault(
  code : @core.Refusal,
  file : String,
  line : Int32,
  message : String,
  fix : String,
  also? : String,
) -> @core.Fault {
  { code, message, fix, at: Some({ file, line, also, commit: None, }), }
}

///|
/// A flaw of the syntax as a fault: of the file it is in, or of what a
/// command was given.
fn syntax(flaw : @kith.Flaw, path? : String) -> @core.Fault {
  {
    code: Syntax,
    message: flaw.message,
    fix: "\{flaw.fix} (`\{@core.binary} help \{@core.format_topic}`)",
    at: path.map(file => {
      let at : @core.At = { file, line: flaw.line, also: None, commit: None, }
      at
    }),
  }
}

///|
/// The ledger these files are: every `.kith` file, and the raw files of the
/// chats to be read. `pushed` is what the upstream holds of each raw file that
/// is no longer the same.
pub fn Ledger::read(files : Array[Text], pushed~ : Array[Text] = []) -> Ledger {
  let entries : Array[Entry] = []
  let now = Map::from_array(files)
  let files = files.copy()
  // Two clones read them in one order: of two records at fault, they name one.
  files.sort_by((a, b) => a.0.lexical_compare(b.0))
  let unread = [
    for text in pushed if grew(text.0, text.1, now.get_or_default(text.0, ""))
    is Some(fault) => fault
  ]
  let chats : Map[@kith.Chat, Array[Month]] = Map([])
  let pages = []
  for text in files {
    let (path, text) = text
    match Place::of(path) {
      Some(Raw(chat, month)) =>
        chats.get_or_init(chat, () => []).push({ month, path, text, })
      Some(Media) => ()
      Some(Wiki) => pages.push((path, text))
      None =>
        unread.push(
          fault(
            Misplaced,
            path,
            1,
            "the ledger keeps no file here",
            "move what it holds to where `\{@core.binary} help \{@core.format_topic}` says, then delete it",
          ),
        )
      Some(place) => {
        let file = @kith.File::parse(text)
        for flaw in file.flaws {
          unread.push(syntax(flaw, path~))
        }
        if file.flaws.is_empty() &&
          different(text, @kith.print(file.blocks)) is Some(line) {
          unread.push(
            fault(
              Layout,
              path,
              line,
              "the file is not in the one layout",
              "run `\{@core.binary} fmt`",
            ),
          )
        }
        let writer = if place is Journal(_, by) { Some(by) } else { None }
        for i, block in file.blocks {
          if block.record is Some(record) {
            let entry : Entry = { path, line: file.starts[i], record, writer, }
            entries.push(entry)
            if entry.misplaced() is Some(fault) {
              unread.push(fault)
            }
          }
        }
      }
    }
  }
  let chats = [ for chat, months in chats => collect(chat, months, unread) ]
  {
    entries: FixedArray::from_array(entries),
    chats: FixedArray::from_array(chats),
    pages: FixedArray::from_array(pages),
    unread: FixedArray::from_array(unread),
  }
}

///|
/// The first line, from 1, in which `text` differs from `other`.
fn different(text : String, other : String) -> Int32? {
  guard text != other else { None }
  let other = other.split("\n").to_array()
  let mut number = 0
  for line in text.split("\n") {
    if other.get(number) != Some(line) {
      break
    }
    number += 1
  }
  Some(number + 1)
}

///|
/// The fault of a record that is not in the file its header says.
fn Entry::misplaced(self : Entry) -> @core.Fault? {
  let head = self.record.head
  // A journal's record outside the journal has no writer to say its file.
  let home = match (self.writer, head) {
    (None, Promise(..) | Done(..) | Drop(..)) =>
      "journal/<YYYY>/<MM>/<member>.kith"
    (writer, _) => home(head, writer.unwrap_or(nobody))
  }
  guard self.path != home else { None }
  Some(
    fault(
      Misplaced,
      self.path,
      self.line,
      "`\{head}` belongs in `\{home}`",
      "move the record there, or correct its header",
    ),
  )
}

///|
/// Stands for a writer where the header names its own.
let nobody : @kith.Id = @kith.Id::parse("0").unwrap()

///|
/// When a record was written, for an order two clones agree on: its day, then
/// its place.
fn Entry::when(self : Entry) -> (String, String, Int32) {
  let day = self.record.head.on().map_or("", day => "\{day}")
  (day, self.path, self.line)
}

///|
/// The record of this header's kind and id that is the profile of `id`.
fn Ledger::profile(
  self : Ledger,
  id : @kith.Id,
  kinds : Array[@kith.Kind],
) -> Entry? {
  self.entries
  .iter()
  .find_first(entry => {
    named(entry.record.head) == Some(id) &&
    kinds.contains(entry.record.head.kind())
  })
}

///|
/// The id a profile's header gives; none for a record that is no profile.
fn named(head : @kith.Head) -> @kith.Id? {
  match head {
    Member(id) | Person(id) | Company(id) | Deal(id) => Some(id)
    _ => None
  }
}

///|
/// The member who commits with the git email `email`, whatever its case.
pub fn Ledger::who(self : Ledger, email : String) -> @kith.Id? {
  for entry in self.entries {
    if entry.record.head is Member(id) &&
      entry.record
      .values("email")
      .any(held => held.to_lower() == email.to_lower()) {
      return Some(id)
    }
  }
  None
}

///|
/// The values of the configuration's field `name`.
fn Ledger::config(self : Ledger, name : String) -> Array[String] {
  match self.entries.iter().find_first(entry => entry.record.head is Ledger) {
    Some(entry) => entry.record.values(name)
    None => []
  }
}

///|
/// The size over which a message's file does not go into git, in MiB, when
/// `ledger.kith` sets none.
pub let default_limit : Int32 = 50

///|
/// The size over which a message's file does not go into git, in MiB.
pub fn Ledger::git_limit(self : Ledger) -> Int64 {
  let size = match self.config("git-limit") {
    [size, ..] => @kith.mib(size).unwrap_or(default_limit)
    [] => default_limit
  }
  size.to_int64()
}

///|
/// How many records and raw messages the ledger holds.
pub fn Ledger::counts(self : Ledger) -> (Int32, Int32) {
  (
    self.entries.length(),
    self.chats.fold(init=0, (n, chat) => n + chat.messages.length()),
  )
}
