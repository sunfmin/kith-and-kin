///|
/// The binary's name, as its messages write it.
pub let binary : String = "kith-and-kin"

///|
/// The topic that is the manual of the ledger's files, as a message names it.
pub let format_topic : String = "format"

///|
/// A value or none: in JSON the value or `null`, where `T?` would be an array.
#derive(Eq, Debug)
pub(all) struct Optional[T] {
  value : T?
}

///|
/// What every record of the journal may say beside its own words.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Said {
  /// The record's day; none for today.
  date : Optional[String]
  text : String
  quote : FixedArray[String]
  source : FixedArray[String]
}

///|
/// A field of a profile given a value; an empty one takes the field away.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Given {
  field : String
  value : String
}

///|
/// The record a command writes, by its kind.
#derive(Eq, Debug)
pub(all) enum Draft {
  /// `member`, `person`, `company` or `deal`, the kind's word: made, or its
  /// given fields replaced.
  Profile(kind~ : String, id~ : String, fields~ : FixedArray[Given])
  Collect(
    channel~ : String,
    chat~ : String,
    by~ : Optional[String],
    from~ : String,
    until~ : Optional[String],
  )
  /// Not to be read or suggested: through the day `until`, or for good.
  Aside(channel~ : String, chat~ : String, until~ : Optional[String])
  /// A journal's record: its kind's word, and the words of its header after
  /// it, up to `by`, then for a `set` its values. A promise's id is made from
  /// what it says.
  Journal(kind~ : String, words~ : FixedArray[String], said~ : Said)
}

///|
/// A command, as data: what the binary parsed.
#derive(Eq, Debug)
pub(all) enum Request {
  Doctor
  Init(stages~ : FixedArray[String], dry_run~ : Bool)
  Write(Draft, dry_run~ : Bool)
  Fmt(dry_run~ : Bool)
  /// Puts `file` back from the blob `from` to the blob `to`, `absent` for no
  /// file.
  Restore(file~ : String, from~ : String, to~ : String, dry_run~ : Bool)
  Check
  Sync(dry_run~ : Bool)
  Show(id~ : String, limit~ : Int32)
  /// The profiles of `kind`, its word, with a deal at `stage` and each of
  /// `fields`.
  List(kind~ : String, stage~ : Optional[String], fields~ : FixedArray[Given])
  Promises(overdue~ : Bool, by~ : Optional[String], date~ : Optional[String])
  Quiet(days~ : Int32, date~ : Optional[String])
  Search(text~ : String, limit~ : Int32)
  /// Reads the registered chats again from `again` days before what is held,
  /// or `whole`.
  Fetch(again~ : Int32, whole~ : Bool, dry_run~ : Bool)
  Candidates(limit~ : Int32)
  /// The latest messages of a chat that is not registered.
  Glance(chat~ : String)
  /// Waits for what the member is to act on: `timeout` seconds at most, for a
  /// chat until it is still for `still`; `next` is what the last one answered.
  Wait(still~ : Int32, timeout~ : Int32, next~ : String)
  Missing
  Offload(dry_run~ : Bool)
  /// Writes the file `file` that a message carries, its only one for none, at
  /// `out`: as it is kept with `raw`, else in a format a viewer opens.
  File(source~ : String, file~ : Optional[String], out~ : String, raw~ : Bool)
  Untranscribed
  Transcript(source~ : String, text~ : String, by~ : String, dry_run~ : Bool)
  Pending(chat~ : Optional[String], limit~ : Int32)
}

///|
/// What `doctor` found, and the line that fixes it.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Finding {
  finding : String
  fix : String
}

///|
/// Where a fault is: the file, from the ledger's root, and its line, from 1.
#derive(Eq, Debug)
pub(all) struct At {
  file : String
  line : Int32
  /// The other file it is about: where a profile is missing, or a name is
  /// held already.
  also : String?
  /// The pulled commit that brought it.
  commit : String?
}

///|
/// One reason a command was refused: its code, what happened, its fix, and
/// where, for a fault of the ledger's files.
#derive(Eq, Debug)
pub(all) struct Fault {
  code : Refusal
  message : String
  fix : String
  at : At?
}

///|
/// A record as an answer gives it: where it is, and its text.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Cited {
  file : String
  line : Int32
  record : String
}

///|
/// An open promise.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Promised {
  promise : String
  date : String
  from : String
  to : String
  due : Optional[String]
  overdue : Bool
  text : String
}

///|
/// How far one chat with a person was read: its last line, and the last one
/// `reviewed` names, 0 for none.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Read {
  chat : String
  seq : Int32
  reviewed : Int32
}

///|
/// A declared field that has a value, or several, and the day it was set.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Known {
  field : String
  values : FixedArray[String]
  date : String
}

///|
/// A declared field with no value: what it is for, the values it may take, any
/// for none, and whether one needs a quotation.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Wanted {
  field : String
  purpose : String
  allowed : FixedArray[String]
  quoted : Bool
}

///|
/// A stage and the first day a deal was at it.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Reached {
  stage : String
  date : String
}

///|
/// Where a deal stands, none before its first stage, and each stage it reached.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Moved {
  deal : String
  stage : Optional[String]
  reached : FixedArray[Reached]
}

///|
/// A person, a company or a deal as `list` answers it.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Listed {
  id : String
  name : String
  known : FixedArray[Known]
  deals : FixedArray[Moved]
}

///|
/// What `show` answers of a person, a company or a deal.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Shown {
  kind : String
  id : String
  fields : FixedArray[Given]
  known : FixedArray[Known]
  missing : FixedArray[Wanted]
  stage : Optional[String]
  last_contact : Optional[String]
  promises : FixedArray[Promised]
  chats : FixedArray[Read]
  records : FixedArray[Cited]
}

///|
/// A person not talked with lately: their last day and the days since, none
/// for never.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Silent {
  person : String
  name : String
  last_contact : Optional[String]
  days : Optional[Int32]
}

///|
/// A message's file, named by the SHA-256 of its bytes. Its size is a
/// `Double`, which JSON prints as a number: an `Int64` it prints as a string.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Kept {
  sha256 : String
  size : Double
  content_type : String
  name : String
}

///|
/// A file a message carries: the channel's id of it, and, once the ledger
/// keeps it, its bytes' name.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Carried {
  file : String
  kept : Optional[Kept]
}

///|
/// A message as an answer gives it: `source` is what a record writes to name
/// it.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Heard {
  source : String
  chat : String
  seq : Int32
  at : String
  sender : String
  kind : String
  text : String
  files : FixedArray[Carried]
  transcripts : FixedArray[String]
  recalled : Bool
}

///|
/// What is not reviewed of one chat: the messages of the lines after
/// `reviewed` up to `seq`, the line to review to.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Pending {
  chat : String
  reviewed : Int32
  seq : Int32
  messages : FixedArray[Heard]
}

///|
/// What a collected chat holds, as a wiki opportunity counts it: its
/// messages, their senders, the locations and the files shared, its last raw
/// line, and the last one `wiki/INDEX.md` says its pages hold, 0 for none.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Tally {
  messages : Int32
  senders : Int32
  locations : Int32
  files : Int32
  latest_seq : Int32
  indexed_seq : Int32
}

///|
/// A chat worth wiki pages: `kind` `create` for one no page holds yet,
/// `update` for one whose raw files grew past what its pages hold.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Opportunity {
  chat : String
  kind : String
  stats : Tally
  why : String
  next : String
}

///|
/// A line of a wiki page, as `search` answers it.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Paged {
  file : String
  line : Int32
  text : String
}

///|
/// Messages whose file is not where the team can read it, and what mends it.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Lacking {
  messages : FixedArray[Heard]
  fix : String
}

///|
/// How many raw lines a chat grew by.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Grown {
  chat : String
  lines : Int32
}

///|
/// What could not be fetched, a chat or one message's file, and why.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Failed {
  what : String
  error : String
}

///|
/// A chat that is not registered: its id, as `collect` takes it, and its name.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Candidate {
  chat : String
  name : String
}

///|
/// A message of a chat that is not registered: answered to be judged, and kept
/// nowhere.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Glimpse {
  at : String
  sender : String
  kind : String
  text : String
}

///|
/// What `wait` found to act on: what is not reviewed of one chat, and how many
/// lines are left after it; a promise come due; a chat to judge; nothing.
#derive(Eq, Debug)
pub(all) enum Woke {
  Chat(Pending, left~ : Int32)
  Reminder(Promised)
  Candidate(Candidate)
  Nothing
}

///|
/// A file too large for git, which `sync` leaves on this machine.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Left {
  file : String
  size : Double
}

///|
/// What a command answers, printed in words or as one JSON object. Its lists are
/// `FixedArray`s: `moon prove` 0.1.20261126 cannot read an `Array` in an
/// enum's payload.
#derive(Eq, Debug)
pub(all) enum Answer {
  /// `doctor`'s answer: the ledger and the member it found, the variable
  /// `wxread`'s keys are taken from, and each finding with its fix.
  Doctor(
    ledger~ : Optional[String],
    who~ : Optional[String],
    keys~ : Optional[String],
    findings~ : FixedArray[Finding],
  )
  /// A write that changed `files`, and the lines that take it back; none
  /// changed when it was all there already. `record` is the one it wrote or
  /// found; `readers`, `collect`'s alone, who will read the chat.
  Wrote(
    files~ : FixedArray[String],
    record~ : Optional[String],
    undo~ : FixedArray[String],
    readers~ : Optional[String],
  )
  /// `init`'s answer: what it made, which no command of the tool takes back.
  Made(ledger~ : String, files~ : FixedArray[String])
  /// A ledger with no fault.
  Checked(records~ : Int32, messages~ : Int32)
  /// What `sync` committed, how many commits it pulled and sent, and the
  /// files it left.
  Synced(
    files~ : FixedArray[String],
    pulled~ : Int32,
    pushed~ : Int32,
    left~ : FixedArray[Left],
  )
  Shown(Shown)
  Listed(FixedArray[Listed])
  Promises(FixedArray[Promised])
  Quiet(FixedArray[Silent])
  /// What `search` found, records and messages newest first, the wiki's lines
  /// in the order of their files, and how many there are in all.
  Found(
    records~ : FixedArray[Cited],
    messages~ : FixedArray[Heard],
    wiki~ : FixedArray[Paged],
    total~ : Int32,
  )
  /// What `fetch` added to each chat, what it could not read, and the chats
  /// fetched that are worth wiki pages.
  Fetched(
    chats~ : FixedArray[Grown],
    failed~ : FixedArray[Failed],
    wiki~ : FixedArray[Opportunity],
  )
  Candidates(FixedArray[Candidate])
  Glanced(chat~ : String, FixedArray[Glimpse])
  /// What `wait` found, and what to give the next one.
  Woke(Woke, next~ : String)
  Missing(missing~ : Lacking, waiting~ : Lacking)
  /// The files `offload` moved to the store.
  Offloaded(FixedArray[String])
  /// A message's file, written at `path` as `content_type`, which is the
  /// kept one's unless it was decoded.
  File(path~ : String, Kept, content_type~ : String)
  Untranscribed(FixedArray[Heard])
  /// The raw file a transcript was added to; none when it was there already.
  Transcribed(Optional[String])
  /// What is not reviewed of each chat, how many lines are left after it, and
  /// the chats asked for that are worth wiki pages.
  Pending(FixedArray[Pending], left~ : Int32, wiki~ : FixedArray[Opportunity])
  /// A refusal, naming every fault at once.
  Refused(error~ : String, faults~ : FixedArray[Fault])
}

///|
/// Who will read a collected chat: what `collect`'s help and answer say.
pub let readers : String = "Everyone who can clone the ledger's repository will read every message of this chat from that day on, for good: git keeps what was pushed, so it cannot be taken back once synced."

///|
/// The answer when the arguments did not parse: `message` says why.
pub fn Answer::usage(message : String) -> Answer {
  Answer::refuse(
    Usage,
    message,
    "run `\{binary} --help`, then the command with what it takes",
  )
}

///|
/// The answer refusing for `code`: `message` says what happened, `fix` what
/// to do.
pub fn Answer::refuse(code : Refusal, message : String, fix : String) -> Answer {
  Refused(error=message, faults=[{ code, message, fix, at: None, }])
}

///|
/// The answer refusing for `faults`, at least one.
pub fn Answer::faults(faults : Array[Fault]) -> Answer {
  let error = match faults {
    [fault] => fault.message
    _ => "\{faults.length()} faults"
  }
  Refused(error~, faults=FixedArray::from_array(faults))
}

///|
/// The exit code: derived here, from the first fault's refusal.
pub fn Answer::exit_code(
  self : Answer,
) -> ExitCode where {
  proof_ensure: result => 0 <= result.code && result.code <= 125,
} {
  match self {
    Refused(faults~, ..) =>
      if faults.length() > 0 {
        faults[0].code.exit_code()
      } else {
        ExitCode::new(1)
      }
    _ => ExitCode::new(0)
  }
}
