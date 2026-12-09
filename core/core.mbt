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
  /// A journal's record: its kind's word, and the words of its header after
  /// it, up to `by`. A promise's id is made from what it says.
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
  Promises(overdue~ : Bool, by~ : Optional[String], date~ : Optional[String])
  Quiet(days~ : Int32, date~ : Optional[String])
  Search(text~ : String, limit~ : Int32)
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
/// What `show` answers of a person, a company or a deal.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Shown {
  kind : String
  id : String
  fields : FixedArray[Given]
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
/// A message found: what a `source` writes to name it, none for one the
/// channel gave no id.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Heard {
  source : Optional[String]
  chat : String
  seq : Int32
  at : String
  sender : String
  kind : String
  text : String
  transcripts : FixedArray[String]
  recalled : Bool
}

///|
/// A file too large for git, which `sync` leaves on this machine. Its size is a
/// `Double`, which JSON prints as a number: an `Int64` it prints as a string.
#derive(Eq, Debug, ToJson, @json.FromJson)
pub(all) struct Left {
  file : String
  size : Double
}

///|
/// What a command answers: the one JSON object it prints. Its lists are
/// `FixedArray`s: `moon prove` 0.1.20261126 cannot read an `Array` in an
/// enum's payload.
#derive(Eq, Debug)
pub(all) enum Answer {
  /// `doctor`'s answer: the ledger and the member it found, and each finding
  /// with its fix.
  Doctor(
    ledger~ : Optional[String],
    who~ : Optional[String],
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
  Promises(FixedArray[Promised])
  Quiet(FixedArray[Silent])
  /// What `search` found, newest first, and how many there are in all.
  Found(
    records~ : FixedArray[Cited],
    messages~ : FixedArray[Heard],
    total~ : Int32,
  )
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
