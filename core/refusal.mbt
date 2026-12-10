///|
/// Why `kith-and-kin` refused a command: first what stops a command, then, from
/// `Syntax` on, each rule of the ledger a file breaks.
#derive(Eq, Debug)
pub(all) enum Refusal {
  Usage
  NoLedger
  LedgerThere
  NoGit
  NoMember
  NotYours
  Unknown
  ChangedSince
  Unsaved
  NoUpstream
  Conflict
  GitFailed
  NoWxread
  WxreadFailed
  NoWechat
  NoSuggest
  Claimed
  NoStore
  StoreFailed
  NoFile
  Syntax
  Layout
  Misplaced
  NoProfile
  HeldTwice
  NoSource
  NotVerbatim
  NotOpen
  NoStage
  NoField
  NotAllowed
  Unquoted
  RawLine
  RawSeq
  RawChanged
  NotCollected
  GroupTwice
}

///|
/// Every refusal, in the order the manual lists them.
pub fn Refusal::all() -> Array[Refusal] {
  [
    Usage,
    NoLedger,
    LedgerThere,
    NoGit,
    NoMember,
    NotYours,
    Unknown,
    ChangedSince,
    Unsaved,
    NoUpstream,
    Conflict,
    GitFailed,
    NoWxread,
    WxreadFailed,
    NoWechat,
    NoSuggest,
    Claimed,
    NoStore,
    StoreFailed,
    NoFile,
    Syntax,
    Layout,
    Misplaced,
    NoProfile,
    HeldTwice,
    NoSource,
    NotVerbatim,
    NotOpen,
    NoStage,
    NoField,
    NotAllowed,
    Unquoted,
    RawLine,
    RawSeq,
    RawChanged,
    NotCollected,
    GroupTwice,
  ]
}

///|
/// The code a refusal is printed as, and what it means.
fn Refusal::row(self : Refusal) -> (String, String) {
  match self {
    Usage =>
      (
        "usage", "The arguments do not parse: the message names what is wrong, and the command's `--help` says what it takes.",
      )
    NoLedger =>
      (
        "no_ledger", "No ledger: neither `--dir`, `KITH_DIR` nor a directory from this one upward holds `ledger.kith`.",
      )
    LedgerThere =>
      (
        "ledger_there", "`init` was given stages for a ledger that is there with others.",
      )
    NoGit =>
      (
        "no_git", "git is not installed, or the ledger is not in a git repository.",
      )
    NoMember =>
      (
        "no_member", "The git email of this repository is no member's, so a record would have no writer.",
      )
    NotYours =>
      (
        "not_yours", "A member registers, and transcribes, only the chats they collect themselves.",
      )
    Unknown =>
      (
        "unknown", "No person, company, deal, member, chat or message has the id asked for, or `ledger.kith` has no such stage, field or value.",
      )
    ChangedSince =>
      (
        "changed_since", "`restore` found the file changed since the write it takes back: putting it back would lose that change.",
      )
    Unsaved =>
      (
        "unsaved", "`sync` found a merge or rebase begun and not ended, or its pull changes a file that is changed here and is none of the ledger's.",
      )
    NoUpstream => ("no_upstream", "The branch has no upstream to send to.")
    Conflict =>
      (
        "conflict", "The pull changes the same lines as this member's commits. Nothing was sent, and the commits and files are as before the pull.",
      )
    GitFailed =>
      (
        "git_failed", "git, or the disk, failed: the message holds what it said.",
      )
    NoWxread => ("no_wxread", "`wxread`, which reads WeChat, is not installed.")
    WxreadFailed =>
      (
        "wxread_failed", "`wxread` failed, or answered what this version does not read: the message holds what it said.",
      )
    NoWechat =>
      (
        "no_wechat", "WeChat is not running on this Mac, so no message would come.",
      )
    NoSuggest =>
      (
        "no_suggest", "`ledger.kith` does not ask for suggestions, so no chat that is not registered is read.",
      )
    Claimed =>
      (
        "claimed", "The chat is not one to look at: it is registered, set aside, or an official account's.",
      )
    NoStore =>
      (
        "no_store", "`ledger.kith` has no `store`, or the environment lacks its credentials.",
      )
    StoreFailed =>
      (
        "store_failed", "The store refused, did not answer, or gave back other bytes: the message says which.",
      )
    NoFile =>
      (
        "no_file", "The message has no file, or its file is not kept where this machine can read it.",
      )
    Syntax => ("syntax", "Rule 1: a line of a `.kith` file does not read.")
    Layout =>
      ("layout", "Rule 1: a `.kith` file is not laid out as `fmt` would.")
    Misplaced =>
      (
        "misplaced", "Rule 1: a record or a file is not where the ledger keeps its kind, or a journal's record is not `by` the member whose file it is in.",
      )
    NoProfile =>
      (
        "no_profile", "Rule 2: a member, person, company or deal is named that has no profile.",
      )
    HeldTwice =>
      (
        "held_twice", "Rule 2: two records hold one id, one `wechat` id, one email, one phone or one chat to collect.",
      )
    NoSource =>
      (
        "no_source", "Rule 3: a `source` is no message of the raw files, a `reviewed` names a line they do not have, or a record quotes with no source.",
      )
    NotVerbatim =>
      (
        "not_verbatim", "Rule 3: a quotation is not, character for character, in the text or a transcript of a source of its record.",
      )
    NotOpen =>
      (
        "not_open", "Rule 4: a `done` or `drop` settles a promise there is not, one settled already, or one made later.",
      )
    NoStage =>
      (
        "no_stage", "Rule 5: a deal moved to a stage `ledger.kith` does not list.",
      )
    NoField =>
      (
        "no_field", "Rule 5: a `set` names a field `ledger.kith` does not declare of a person, a company or a deal, whichever it is of.",
      )
    NotAllowed =>
      (
        "not_allowed", "Rule 5: a `set` gives a value its field may not take, or several where it takes one.",
      )
    Unquoted =>
      (
        "unquoted", "Rule 5: a `set` of a field that needs a quotation has none.",
      )
    RawLine =>
      ("raw_line", "Rule 6: a line of a raw file is not one the tool writes.")
    RawSeq =>
      (
        "raw_seq", "Rule 6: a chat's `seq` has a gap, a repeat or a line out of order.",
      )
    RawChanged =>
      (
        "raw_changed", "Rule 6: a raw file lost or changed a line that was pushed: it may only grow.",
      )
    NotCollected =>
      ("not_collected", "Rule 6: a chat has raw files and no `collect`.")
    GroupTwice =>
      ("group_twice", "Rule 6: a group is collected by two members.")
  }
}

///|
pub impl @help.Table for Refusal with fn code(self) {
  self.row().0
}

///|
pub impl @help.Table for Refusal with fn help(self) {
  self.row().1
}

///|
/// An exit code: 0 for an answer, 1 to 125 for a refusal, so it never reads
/// as a signal or a shell's own code. Its one constructor checks the bound.
#derive(Eq, Debug)
pub struct ExitCode {
  code : Int32
}

///|
/// The only way to make an exit code: `moon prove` refuses one past 125.
pub fn ExitCode::new(
  code : Int32,
) -> ExitCode where {
  proof_require: 0 <= code && code <= 125,
} {
  { code, }
}

///|
/// The code, for the process to exit with.
pub fn ExitCode::get(self : ExitCode) -> Int32 {
  self.code
}

///|
/// The exit code a command refused for this reason exits with: one of its own
/// for a rule of the ledger broken, by a file that is there or by what a write
/// would leave.
pub fn Refusal::exit_code(
  self : Refusal,
) -> ExitCode where {
  proof_ensure: result => 1 <= result.code && result.code <= 3,
} {
  match self {
    Usage => ExitCode::new(2)
    NoLedger
    | LedgerThere
    | NoGit
    | NoMember
    | NotYours
    | Unknown
    | ChangedSince
    | Unsaved
    | NoUpstream
    | Conflict
    | GitFailed
    | NoWxread
    | WxreadFailed
    | NoWechat
    | NoSuggest
    | Claimed
    | NoStore
    | StoreFailed
    | NoFile => ExitCode::new(1)
    _ => ExitCode::new(3)
  }
}
