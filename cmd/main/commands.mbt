///|
/// Who runs a command, and for what.
let at_first : String = "Run first, by the agent"

///|
let to_write : String = "Run by the agent, to write a record"

///|
let to_collect : String = "Run by the agent or a timer, to collect WeChat"

///|
let to_ask : String = "Run by the agent, to ask"

///|
let to_keep : String = "Run by the agent, to keep the ledger whole and share it"

///|
/// The binary's commands, each answering its help.
enum Command {
  Doctor
  Init
  Help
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
  Wait
  Fetch
  Candidates
  Glance
  Missing
  File
  Offload
  Untranscribed
  Transcript
  Pending
  Show
  List
  Promises
  Quiet
  Search
  Check
  Fmt
  Sync
  Restore
}

///|
let commands : Array[Command] = [
  Doctor,
  Init,
  Help,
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
  Wait,
  Fetch,
  Candidates,
  Glance,
  Missing,
  File,
  Offload,
  Untranscribed,
  Transcript,
  Pending,
  Show,
  List,
  Promises,
  Quiet,
  Search,
  Check,
  Fmt,
  Sync,
  Restore,
]

///|
let dry_run : @help.Arg = @help.Arg::flag(
  "dry-run",
  help="Writes nothing: decides as the command would, and answers the same.",
)

///|
let date : @help.Arg = @help.Arg::option(
  "date",
  value_name="DATE",
  help="The day to answer for, `YYYY-MM-DD`; today, where this machine is, unless given.",
)

///|
fn limit(of_ : String) -> @help.Arg {
  @help.Arg::option(
    "limit",
    value_name="N",
    default="20",
    help="The most \{of_} to answer, the newest first; at least 1.",
  )
}

///|
/// A command that makes or edits a profile: its flags are the kind's fields.
fn profile(kind : @kith.Kind, text : String) -> @help.CommandHelp {
  let args = [
    @help.Arg::positional(
      "id",
      help="Its id, which names its file: lowercase letters, digits and `-`.",
    ),
  ]
  for field in kind.fields() {
    args.push(
      @help.Arg::option(
        field.name,
        value_name=field.name.to_upper(),
        repeatable=field.many,
        help=field.help,
      ),
    )
  }
  args.push(dry_run)
  @help.CommandHelp::new(
    kind.word(),
    group=to_write,
    text=text +
      "\n\nMakes the profile, or sets the fields given in the one there is and leaves the rest. A field given several times takes those values in place of all it had; given `''`, it is taken away.\n\n{const:wrote}",
    args~,
  )
}

///|
/// A command that writes a record of the journal.
fn journal(
  kind : @kith.Kind,
  args : Array[@help.Arg],
  text : String,
) -> @help.CommandHelp {
  @help.CommandHelp::new(
    kind.word(),
    group=to_write,
    text=text +
      "\n\nWrites `\{kind.form()}` at the end of the journal of its month, in the file of the member who runs it: the one whose email git has here.\n\n{const:wrote}",
    args=[
      ..args,
      @help.Arg::option(
        "text",
        value_name="TEXT",
        help="What the record says, in your own words, on as many lines as it takes; `-` reads it from stdin.",
      ),
      @help.Arg::option(
        "quote",
        value_name="WORDS",
        repeatable=true,
        help="Words of a source, character for character, on one line; one for each quotation.",
      ),
      @help.Arg::option(
        "source",
        value_name="MESSAGE",
        repeatable=true,
        help="A message it comes from, `<channel>:<member>/<chat>/<message id>`, as `kith-and-kin search` answers it; one for each.",
      ),
      @help.Arg::option(
        "date",
        value_name="DATE",
        help="The day it happened, `YYYY-MM-DD`; today, where this machine is, unless given. Give it when you may run the line again on another day.",
      ),
      dry_run,
    ],
  )
}

///|
/// What every write answers, placed in each one's help.
let wrote : String =
  #|It reads the ledger on this machine and checks what it would leave by the rules `kith-and-kin check` keeps, before it writes: a fault it would add is refused, nothing written. It answers `{"changed": true, "files": ["people/li-na.kith"], "record": "person li-na\n  name  李娜\n", "undo": ["kith-and-kin restore …"]}`: the file it wrote, the record as it is written there, and the line that puts the file back. Run again, it answers `"changed": false`, no file and no `undo`. Nothing leaves this machine until `kith-and-kin sync`.

///|
/// How to have a message's text exact, placed in the help of each command
/// whose messages are read to be quoted.
let exact : String =
  #|In words, a text of several lines is indented under `text`: to copy words for a `--quote` exactly as they were sent, run it with `--json`.

///|
impl @help.Command for Command with fn help(self) {
  match self {
    Doctor =>
      @help.CommandHelp::new(
        "doctor",
        group=at_first,
        text=(
          #|Says whether this machine can work on a ledger: reads everything, changes nothing.
          #|
          #|It looks for git, for the ledger, for the member whose email git has there, who is the writer of what you record, and, where `ledger.kith` has a `store`, whether the store answers. It runs `wxread doctor` and passes on its findings, each beginning `wxread:`, among them a key file that is not there or that `wxread` refuses; they matter only where WeChat is read, which needs `wxread` {const:wxread_release} or newer.
          #|
          #|It answers `{"ledger": "/path", "member": "felix", "wxread_keys": "{const:keys_file}", "findings": [{"finding": "…", "fix": "…"}]}`: the ledger's root and the member's id, `null` for one not found; the variable `wxread`'s keys are taken from, `{const:keys_file}` (the file it names) or `WXREAD_KEYS` (the keys themselves), `null` for neither, and never the keys; and what to fix, empty when there is nothing.
        ),
      )
    Init =>
      @help.CommandHelp::new(
        "init",
        group=at_first,
        text=(
          #|Makes a new ledger in `--dir`, or in this directory, with a git repository when it is not the top of one.
          #|
          #|Run it once for a team; the others clone the repository. It writes `ledger.kith`, which holds the stages of a deal and may declare the fields you want known of each person, company or deal, a size limit and a store ([format](help:format)): edit it by hand. Next, each member runs `kith-and-kin member`.
          #|
          #|It answers `{"changed": true, "ledger": "/path", "made": [".git", "ledger.kith"], "undo": null, "irreversible": "…"}`; in a ledger already there, `"changed": false` and nothing made. No command takes it back: delete what it made. It refuses `ledger_there` when `--stage` gives other stages than the ledger there has.
        ),
        args=[
          @help.Arg::option(
            "stage",
            value_name="STAGE",
            repeatable=true,
            help="A stage a deal moves through, one word; one for each, in order. Unless given: {const:stages}.",
          ),
          dry_run,
        ],
      )
    Help =>
      @help.CommandHelp::new(
        "help",
        group=at_first,
        text="Shows one topic of this manual, or all of it.",
        args=[
          @help.Arg::positional(
            "topic",
            help="The topic, or `all` for the whole manual; none answers the index.",
            required=false,
          ),
        ],
      )
    Member =>
      profile(
        Member,
        (
          #|Writes a member's profile: one of the team, who writes the ledger.
          #|
          #|Run it for yourself before any record: a new member's email is the one git has here, unless `--email` is given.
        ),
      )
    Person =>
      profile(Person, "Writes a person's profile: someone the team knows.")
    Company => profile(Company, "Writes a company's profile.")
    Deal =>
      profile(
        Deal,
        "Writes a deal's profile: its people and its company. `kith-and-kin stage` moves it.",
      )
    Collect =>
      @help.CommandHelp::new(
        "collect",
        group=to_write,
        text=(
          #|Registers a chat of yours to be collected, whole, into the ledger.
          #|
          #|**{const:readers}** Ask the member before you run it.
          #|
          #|Only the member who runs it registers a chat, in their own file: another's is refused `not_yours`. A group is collected by one member only, `group_twice`. A chat registered already is changed to what is given here: run it again with `--until` to stop. One that was set aside no longer is. It reads nothing itself: `kith-and-kin fetch` does, on the computer where WeChat is logged in, a Mac or a Windows PC. After you move `--from` back, run `kith-and-kin fetch --whole` once.
          #|
          #|{const:wrote} Beside these, `readers` says again who will read the chat.
        ),
        args=[
          @help.Arg::positional("channel", help="Where the chat is.", values=[
            ("wechat", "WeChat."),
          ]),
          @help.Arg::positional(
            "chat",
            help="The channel's own id of the chat: a person's WeChat id, or a group's, which ends in `@chatroom`.",
          ),
          @help.Arg::option(
            "from",
            value_name="DATE",
            help="The first day collected, `YYYY-MM-DD`, the member's own day; required.",
          ),
          @help.Arg::option(
            "until",
            value_name="DATE",
            help="The last day collected; without it, there is none.",
          ),
          @help.Arg::option(
            "by",
            value_name="MEMBER",
            help="Who collects it: the member who runs this, the only one it takes.",
          ),
          dry_run,
        ],
      )
    Aside =>
      @help.CommandHelp::new(
        "aside",
        group=to_write,
        text=(
          #|Sets a chat of yours aside: one that is not registered is no longer read or suggested.
          #|
          #|Run it when `kith-and-kin wait` or `kith-and-kin candidates` suggested a chat and it is not one for the ledger. When the member said so, for good, with no `--until`. When you judged so yourself, with `--until` a day some weeks away: what is said in it after that day has it suggested again.
          #|
          #|It is written in your own file, where the team reads the chat's id and no word of it. Run again, it changes the day. `kith-and-kin collect` takes it away by registering the chat; a chat registered already is refused, `held_twice`.
          #|
          #|{const:wrote}
        ),
        args=[
          @help.Arg::positional("channel", help="Where the chat is.", values=[
            ("wechat", "WeChat."),
          ]),
          @help.Arg::positional(
            "chat",
            help="The channel's own id of the chat, as `kith-and-kin wait` answers it.",
          ),
          @help.Arg::option(
            "until",
            value_name="DATE",
            help="The last day it is set aside, `YYYY-MM-DD`; for good unless given.",
          ),
          dry_run,
        ],
      )
    Talk =>
      journal(
        Talk,
        [@help.Arg::positional("person", help="Who it was with, their id.")],
        "Records what a conversation with a person came to.",
      )
    Fact =>
      journal(
        Fact,
        [@help.Arg::positional("about", help="The person or company, its id.")],
        "Records a thing worth remembering of a person or a company.",
      )
    Promise =>
      journal(
        Promise,
        [
          @help.Arg::positional(
            "from",
            help="Who promised: a member's id or a person's.",
          ),
          @help.Arg::positional(
            "to",
            help="Whom they promised: a person's id or a member's.",
          ),
          @help.Arg::option(
            "due",
            value_name="DATE",
            help="The day it is due by, `YYYY-MM-DD`, or the time, with its offset, `2026-12-15T14:00+08:00`.",
          ),
        ],
        "Records a promise, by a member or to one. The tool makes its id, the word after `promise` in `record`. Two reminders of one thing are two promises, each with its time.",
      )
    Done =>
      journal(
        Done,
        [@help.Arg::positional("promise", help="The promise's id.")],
        "Records that an open promise was kept.",
      )
    Drop =>
      journal(
        Drop,
        [@help.Arg::positional("promise", help="The promise's id.")],
        "Records that an open promise no longer holds.",
      )
    Stage =>
      journal(
        Stage,
        [
          @help.Arg::positional("deal", help="The deal's id."),
          @help.Arg::positional(
            "stage",
            help="The stage it moved to, one of those `ledger.kith` lists.",
          ),
        ],
        "Records that a deal moved to a stage.",
      )
    Set =>
      journal(
        Set,
        [
          @help.Arg::positional(
            "id",
            help="The person, the company or the deal, its id.",
          ),
          @help.Arg::positional(
            "field",
            help="The field, one `ledger.kith` declares of its kind ([format](help:format)).",
          ),
          @help.Arg::option(
            "value",
            value_name="VALUE",
            repeatable=true,
            help="Its value, on one line; one for each where the field takes several. They replace all it had. Required.",
          ),
        ],
        "Records the value of a field this ledger declares, as `missing` in `kith-and-kin show` asks for it. It refuses `no_field` for a field not declared, `not_allowed` for a value the field may not take, and `unquoted` where the field needs a `--quote`.",
      )
    Reviewed =>
      journal(
        Reviewed,
        [
          @help.Arg::positional(
            "chat",
            help="The chat, `<channel>:<member>/<chat>`, as `kith-and-kin show` answers it.",
          ),
          @help.Arg::positional(
            "seq",
            help="The `seq` of the last line that was read ([raw](help:raw)).",
          ),
        ],
        "Records that a chat was read up to a line of its raw files, whether or not anything was worth a record.",
      )
    Wait =>
      @help.CommandHelp::new(
        "wait",
        group=to_collect,
        text=(
          #|Blocks until there is something for you to act on, answers that one thing, and ends.
          #|
          #|Run it to work beside a member who answers people on WeChat, on the computer where WeChat is logged in: act on what it answers, then run it again with the `next` it gave ([round](help:round)). It sends nothing. It answers the first there is of:
          #|
          #|- `{"woke": "chat", "pending": [{"chat", "reviewed", "seq", "messages"}], "left": 0, "next": "…"}`: in a chat you registered, others spoke last, nobody reviewed it, and it has been still for `--still` seconds, or went on for {const:longest}. It is collected first, as `kith-and-kin fetch` does, and `pending` and `left` are as `kith-and-kin pending` answers them. Of several chats, the one that waited longest. Until you run `kith-and-kin reviewed`, or the member writes in the chat, the next run answers it again.
          #|- `{"woke": "reminder", "promises": [<promise>], "next": "…"}`: an open promise you made came due, its day begun or its time reached; as `kith-and-kin promises` answers it.
          #|- `{"woke": "candidate", "candidates": [{"chat", "name"}], "next": "…"}`: only where `ledger.kith` has `suggest yes` ([format](help:format)): a chat active in the last three days that is neither registered nor set aside. Judge it with `kith-and-kin glance`.
          #|- `{"woke": "nothing", "next": "…"}`: `--timeout` passed.
          #|
          #|`next` names the reminders and candidates told already, so that a run given it tells none twice. Nothing else keeps that: a run without `--next` starts from everything open. {const:exact}
          #|
          #|It refuses `wxread_failed` when `wxread` fails, or does not answer in 30 seconds, and `no_wechat` when nothing is ready and WeChat is not running: do the fix, then run it again with the same `--next`. It asks `wxread` which chats have something new every 10 seconds at most, and reads the messages of registered chats alone. Stopped or killed, it leaves no process, and what it collected stays.
        ),
        args=[
          @help.Arg::option(
            "still",
            value_name="SECONDS",
            default="20",
            help="How long a chat must be still before it is answered, since people send one sentence as several messages; at least 1.",
          ),
          @help.Arg::option(
            "timeout",
            value_name="SECONDS",
            default="540",
            help="How long to wait at most; at least 1. A read of WeChat under way at the end may take some 30 seconds more: give a minute less than your shell lets a command run.",
          ),
          @help.Arg::option(
            "next",
            value_name="NEXT",
            help="The `next` the last run answered; without it, everything open is told again.",
          ),
        ],
      )
    Glance =>
      @help.CommandHelp::new(
        "glance",
        group=to_collect,
        text=(
          #|Shows the latest {const:glimpses} messages of one WeChat chat that is not registered, with a person or a group, for you to judge whether to suggest it.
          #|
          #|**The messages go to whatever model you run on**, and the tool writes them nowhere: write none of them down yourself. It reads them only where `ledger.kith` has `suggest yes` ([format](help:format)), which the team decides; else it refuses `no_suggest`.
          #|
          #|If the chat belongs in the ledger, suggest it to the member, saying why: only they agree to `kith-and-kin collect`. If not, run `kith-and-kin aside`, so that it is not read again.
          #|
          #|It answers `{"chat": "wxid_abc123", "glance": [{"at", "sender", "kind", "text"}]}`, the oldest first, `sender` a name, `""` for a notice. It refuses `claimed` for a chat that is registered, set aside or an official account's.
        ),
        args=[
          @help.Arg::positional(
            "chat",
            help="WeChat's id of the chat, as `kith-and-kin wait` and `candidates` answer it.",
          ),
        ],
      )
    Fetch =>
      @help.CommandHelp::new(
        "fetch",
        group=to_collect,
        text=(
          #|Copies what is new in the WeChat chats you registered into the ledger's raw files, with their images, videos, files, stickers and voice messages, and ends.
          #|
          #|Run it at the start of a round ([round](help:round)), or from a timer, on the computer where you are logged in to WeChat, a Mac or a Windows PC. It reads WeChat through `wxread`, which takes WeChat's directory from `WXREAD_DATA_DIR` when it is not where WeChat keeps it by default. Its keys, which `wxread keys --help` says how to get, at the QR screen before logging in, are best kept in a file only you can read, named by `{const:keys_file}`: it is passed to `wxread` as `--keys <file>` on every call, and the keys are in no variable. Without it, `wxread` reads the keys themselves from `WXREAD_KEYS`. Where several accounts are logged in, `{const:account}` names yours. It reads only the chats `kith-and-kin collect` registered for you, from their first day to their last, where this machine is.
          #|
          #|It reads again the days before the newest message it holds, to see a message synced late and one taken back, and adds nothing twice. A message its sender took back after it was fetched stays, and a `recalled` line says so. A file WeChat does not hold is tried again on each run: `kith-and-kin missing` lists them.
          #|
          #|Each file's bytes go to the `store` of `ledger.kith`, or without one into the ledger's `media`, before the line that names them is written ([raw](help:raw)). A store needs `{const:store_key}` and `{const:store_secret}` in the environment.
          #|
          #|It answers `{"changed": true, "chats": [{"chat": "wechat:felix/wxid_abc123", "lines": 12}], "failed": [{"what": "wechat:felix/wxid_abc123/7312346", "error": "…"}], "wiki_opportunities": [], "undo": null, "irreversible": "…"}`: the raw lines each chat grew by, and each chat, or message whose file, could not be read, with what `wxread` said, its fix in it; the rest is fetched. `wiki_opportunities` are the chats fetched that are worth wiki pages, to create or to update ([wiki](help:wiki)). With nothing new, `"changed": false`. It refuses `wxread_failed` when every chat failed; any other refusal may come after some pages were written, and they stay.
          #|
          #|Killed at any point, run it again: it goes on from what it wrote. Two at once wait for each other. `--dry-run` reads all it would, files too, and stores nothing.
        ),
        args=[
          @help.Arg::option(
            "again",
            value_name="DAYS",
            default="7",
            help="How many days before the newest message held are read again; at least 1.",
          ),
          @help.Arg::flag(
            "whole",
            help="Reads each chat again from its first day, instead of `--again`.",
          ),
          dry_run,
        ],
      )
    Candidates =>
      @help.CommandHelp::new(
        "candidates",
        group=to_collect,
        text=(
          #|Lists the WeChat chats active last that are neither registered nor set aside, by name and id alone, for a person to choose from.
          #|
          #|Show them to the member; only they say which to `kith-and-kin collect`. It reads WeChat's list of chats and no message, and stores nothing. A group another member collects is left out, and so are official accounts.
          #|
          #|It answers `{"candidates": [{"chat": "wxid_abc123", "name": "张伟"}]}`, the latest active first; `chat` is what `collect` takes.
        ),
        args=[limit("chats")],
      )
    Missing =>
      @help.CommandHelp::new(
        "missing",
        group=to_collect,
        text=(
          #|Lists the messages of the chats you collect whose file the team cannot read yet, and what mends it.
          #|
          #|It reads the ledger on this machine, not WeChat, and changes nothing.
          #|
          #|It answers `{"missing": {"messages": [<message>], "fix": "…"}, "waiting": {"messages": [<message>], "fix": "…"}}`, each list newest first, a message as [raw](help:raw) says:
          #|
          #|- `missing`: WeChat did not hold a file of it, or `wxread` failed on it (`kith-and-kin fetch` says why, in `failed`). Its `kept` is `null`.
          #|- `waiting`: its file is larger than `git-limit` ([format](help:format)), so it is on this machine alone until a store takes it.
        ),
      )
    File =>
      @help.CommandHelp::new(
        "file",
        group=to_ask,
        text=(
          #|Writes a file that a message carries to a path, from this clone or from the store.
          #|
          #|Run it to look at an image, or to hear or transcribe a voice message, which is an MP3: a transcriber that takes only WAV needs it converted first. The store's needs its credentials, as `kith-and-kin fetch` says, and its bytes are checked against their SHA-256.
          #|
          #|An image WeChat for Mac keeps as `image/wxgf`, its own wrapping of HEVC that no viewer opens, is written as a PNG of it, decoded by `ffmpeg`; `--raw` writes the bytes as they are kept instead, whose SHA-256 is the file's `sha256`.
          #|
          #|It answers `{"path": "/tmp/a.mp3", "sha256": "…", "size": 12636, "content_type": "audio/mpeg", "raw_content_type": "audio/mpeg", "name": ""}`: `content_type`, what is at `path`; `raw_content_type`, what the ledger keeps, `sha256` and `size` being of those bytes; `name`, the one it was sent under, `""` for none. They differ for a decoded `image/wxgf`, written as `image/png`. A file already at `--out` is replaced. It refuses `no_file` when the message carries none, or it is not kept where this machine can read it, or a `wxgf` image cannot be decoded: install `ffmpeg`, or give `--raw`.
        ),
        args=[
          @help.Arg::positional(
            "source",
            help="The message, as `source` in an answer names it.",
          ),
          @help.Arg::option(
            "file",
            value_name="FILE",
            help="Which of its files, as `files` in an answer names it; needed only when it carries several, as a note does.",
          ),
          @help.Arg::option(
            "out",
            value_name="PATH",
            help="Where to write it; required.",
          ),
          @help.Arg::flag(
            "raw",
            help="Writes the bytes as they are kept, an `image/wxgf` not decoded.",
          ),
        ],
      )
    Offload =>
      @help.CommandHelp::new(
        "offload",
        group=to_keep,
        text=(
          #|Moves the files in this clone's `media` to the store `ledger.kith` configures.
          #|
          #|Run it once after a `store` is added ([format](help:format)), then `kith-and-kin sync`. It puts each file in the store, reads it back, and only then removes it here. **git's history keeps every file that was ever pushed, and its size**: this makes the next clone's files fewer, not its history smaller.
          #|
          #|It needs the store's credentials, as `kith-and-kin fetch` says. It answers `{"changed": true, "moved": ["media/e3/…"], "undo": null, "irreversible": "…"}`. Stopped or killed, run it again: what it moved is in the store, the rest is here.
        ),
        args=[dry_run],
      )
    Untranscribed =>
      @help.CommandHelp::new(
        "untranscribed",
        group=to_collect,
        text=(
          #|Lists the voice messages with no words, of the chats you collect.
          #|
          #|For each one, write its sound with `kith-and-kin file`, transcribe it, and write what was said with `kith-and-kin transcript`. One whose file's `kept` is `null` has no sound yet: `kith-and-kin missing` says what brings it. It reads the ledger on this machine and changes nothing.
          #|
          #|It answers `{"untranscribed": [<message>]}`, newest first, a message as [raw](help:raw) says.
        ),
      )
    Transcript =>
      @help.CommandHelp::new(
        "transcript",
        group=to_collect,
        text=(
          #|Writes down what was said in a message that is not text, so that a record can quote it.
          #|
          #|Only the member who collects the chat runs it, as a raw file has one writer: for another's it refuses `not_yours`. A second transcript with other words is added beside the first.
          #|
          #|It answers `{"changed": true, "added_to": "raw/wechat/felix/wxid_abc123/2026-12.jsonl", "undo": null, "irreversible": "…"}`; when the same words by the same writer are there, `"changed": false` and `null`. The message is then pending again.
        ),
        args=[
          @help.Arg::positional(
            "source",
            help="The message, as `source` in an answer names it.",
          ),
          @help.Arg::option(
            "text",
            value_name="TEXT",
            help="What was said, word for word; `-` reads it from stdin; required.",
          ),
          @help.Arg::option(
            "by",
            value_name="NAME",
            help="Who or what wrote it down, such as a model's name; required.",
          ),
          dry_run,
        ],
      )
    Pending =>
      @help.CommandHelp::new(
        "pending",
        group=to_ask,
        text=(
          #|Shows what nobody reviewed yet: the messages of each chat's raw lines after the last `reviewed`, a page at a time.
          #|
          #|Read the page, write what it came to as records, then run `kith-and-kin reviewed <chat> <seq>` with the page's `chat` and `seq`, and this again for the next page, until `pending` is empty. It reads the ledger on this machine and changes nothing.
          #|
          #|It answers `{"pending": [{"chat": "wechat:felix/wxid_abc123", "reviewed": 4, "seq": 24, "messages": [<message>]}], "left": 130, "wiki_opportunities": []}`: `messages` in the order their lines were added, each as [raw](help:raw) says; `seq`, the line to review up to; `left`, how many lines come after this page, in every chat asked for. A transcript, a file or a recall that was added since shows its message again. `wiki_opportunities` are the chats asked for that are worth wiki pages, to create or to update, whether or not anything is pending ([wiki](help:wiki)). {const:exact}
        ),
        args=[
          @help.Arg::option(
            "chat",
            value_name="CHAT",
            help="Only this chat, `<channel>:<member>/<chat>`.",
          ),
          @help.Arg::option(
            "limit",
            value_name="N",
            default="100",
            help="The most raw lines to answer, in all chats together; at least 1.",
          ),
        ],
      )
    Show =>
      @help.CommandHelp::new(
        "show",
        group=to_ask,
        text=(
          #|Shows a person, a company or a deal: its profile, and what the ledger says of it now.
          #|
          #|A company is shown with what is said of its people and its deals, a deal with what is said of its people and its company. It reads the ledger on this machine, as it is, and changes nothing.
          #|
          #|It answers `{"kind": "deal", "id", "fields": [{"field": "name", "value": "…"}], "known", "missing", "stage", "last_contact", "promises", "chats", "records"}`:
          #|
          #|- `known`: `[{"field", "values": ["…"], "date"}]`, each field `ledger.kith` declares of its kind that has a value, the last one `kith-and-kin set` gave it, and that day.
          #|- `missing`: `[{"field", "purpose", "allowed": ["…"], "quoted"}]`, those that have none: what to ask for next, in the order the ledger declares them; `allowed`, the values one may take, empty for any; `quoted`, whether it needs a `--quote`.
          #|- `stage`: a deal's, the last it moved to; `null` for none.
          #|- `last_contact`: the last day of a `talk` or a raw message with them; `null` for never.
          #|- `promises`: the open ones, as `kith-and-kin promises` answers them.
          #|- `chats`: `[{"chat", "seq", "reviewed"}]`, each collected chat with them, its last line and the last line reviewed, 0 for none: with `seq` past `reviewed`, there is something to read.
          #|- `records`: `[{"file", "line", "record"}]`, the latest of the journal, newest first, each as it is written.
          #|
          #|It refuses `unknown` for an id that is none of the three.
        ),
        args=[@help.Arg::positional("id", help="Its id."), limit("records")],
      )
    List =>
      @help.CommandHelp::new(
        "list",
        group=to_ask,
        text=(
          #|Lists every person, company or deal, or those at a stage or with a field's value.
          #|
          #|Run it to find who stands where, and to count: how many deals reached a stage, how long they took. It reads the ledger on this machine and changes nothing.
          #|
          #|It answers `{"listed": [{"id", "name", "known": [{"field", "values": ["…"], "date"}], "deals": [{"deal", "stage", "reached": [{"stage", "date"}]}]}]}`: `known`, as `kith-and-kin show` answers it; `deals`, those a person or a company is in, and of a deal itself alone; `stage`, where it stands now, `null` before its first; `reached`, each stage it was ever at and the first day it was, in that order.
          #|
          #|It refuses `unknown` for a stage, a field or a value `ledger.kith` does not have, naming those it has.
        ),
        args=[
          @help.Arg::positional("kind", help="What to list.", values=[
            ("person", "People."),
            ("company", "Companies."),
            ("deal", "Deals."),
          ]),
          @help.Arg::option(
            "stage",
            value_name="STAGE",
            help="Only deals now at this stage, or whoever has one there.",
          ),
          @help.Arg::option(
            "field",
            value_name="NAME=VALUE",
            repeatable=true,
            help="Only those whose declared field has this value; of several given, all must hold.",
          ),
        ],
      )
    Promises =>
      @help.CommandHelp::new(
        "promises",
        group=to_ask,
        text=(
          #|Lists the open promises, the soonest due first, those with no day last.
          #|
          #|A promise is open until a `done` or a `drop` settles it, and overdue from the day after it is due, or once its time is past; with `--date`, as that day begins. It reads the ledger on this machine and changes nothing.
          #|
          #|It answers `{"promises": [{"promise": "P12ab", "date": "2026-12-09", "from": "felix", "to": "zhang-wei", "due": "2026-12-15", "overdue": false, "text": "发报价单"}]}`, `due` `null` for none. It refuses `unknown` for a `--member` there is not.
        ),
        args=[
          @help.Arg::flag("overdue", help="Only those overdue."),
          @help.Arg::option(
            "member",
            value_name="MEMBER",
            help="Only those this member made or was made.",
          ),
          date,
        ],
      )
    Quiet =>
      @help.CommandHelp::new(
        "quiet",
        group=to_ask,
        text=(
          #|Lists the people nobody talked with for some days, the longest first.
          #|
          #|A contact is a `talk`, a raw message of the chat with them, sent by either, or one they sent in a group, its day UTC's. It reads the ledger on this machine and changes nothing.
          #|
          #|It answers `{"quiet": [{"person": "li-na", "name": "李娜", "last_contact": "2026-11-10", "days": 32}]}`, both last keys `null` for someone never talked with.
        ),
        args=[
          @help.Arg::option(
            "days",
            value_name="N",
            default="30",
            help="How many days without a contact is quiet; at least 1.",
          ),
          date,
        ],
      )
    Search =>
      @help.CommandHelp::new(
        "search",
        group=to_ask,
        text=(
          #|Finds a text in the journal, in the raw messages and their transcripts, and in the wiki's pages, whatever its case.
          #|
          #|Run it for the `source` of words you want to quote, and before you write a wiki page, for what it holds already. It reads the ledger on this machine and changes nothing.
          #|
          #|It answers `{"records": [{"file", "line", "record"}], "messages": [<message>], "wiki": [{"file", "line", "text"}], "total": 3}`: records and messages newest first, a message as [raw](help:raw) says; each line of a page that holds it, in the order of the pages ([wiki](help:wiki)); `total` counts all that was found, past `--limit` too. {const:exact}
        ),
        args=[
          @help.Arg::positional("text", help="The text to find."),
          limit("records, and messages,"),
        ],
      )
    Check =>
      @help.CommandHelp::new(
        "check",
        group=to_keep,
        text=(
          #|Checks the ledger on this machine by its six rules, and names every fault at once.
          #|
          #|Run it after editing a file by hand; a write checks what it writes, and `kith-and-kin sync` checks everything. It changes nothing.
          #|
          #|1. Every `.kith` file reads, is laid out as `kith-and-kin fmt` would, and is in its place.
          #|2. Every member, person, company and deal named has a profile; no id, `wechat` id, email or phone is held twice, a member's and a person's email among them.
          #|3. A `source` is a message of the raw files, and a quotation is verbatim in the text or a transcript of a source of its record. So is each `<channel>:<member>/<chat>/<message id>` a wiki page cites ([wiki](help:wiki)).
          #|4. `done` and `drop` settle a promise that is open, not before its day.
          #|5. A `stage` is one `ledger.kith` lists; a `set` names a field it declares, with values the field may take, and quotes where the field needs it.
          #|6. A raw file only grew since what was pushed or pulled, its `seq` has no gap or repeat, its chat has a `collect`, and a group is collected by one member.
          #|
          #|It answers `{"checked": {"records": 12, "messages": 340}}`, in words `no fault in 12 records and 340 messages`. With a fault it exits {const:rule_exit} and answers as a refusal does, each fault with its `file`, from the ledger's root, and `line`, and with `also`, the other file it is about, where there is one.
        ),
      )
    Fmt =>
      @help.CommandHelp::new(
        "fmt",
        group=to_keep,
        text=(
          #|Rewrites the ledger's `.kith` files in the one layout ([format](help:format)), losing no comment.
          #|
          #|It answers `{"changed": true, "files": ["people/li-na.kith"], "record": null, "undo": ["kith-and-kin restore …"]}`, every file it rewrote and the lines that put them back; `"changed": false` when there is none. A line that does not read is refused, `syntax`, every one at once, and no file is written.
        ),
        args=[dry_run],
      )
    Sync =>
      @help.CommandHelp::new(
        "sync",
        group=to_keep,
        text=(
          #|Shares this member's work and takes in the others': checks, commits the ledger's files, the wiki's pages among them, takes in the upstream's commits under yours, checks again, and pushes to the branch's upstream.
          #|
          #|The repository may hold other files beside the ledger's. It commits none of them, and leaves one that is changed, staged or not, as it is.
          #|
          #|Run it when a piece of work is recorded, and before you read what others wrote. **What it pushes cannot be taken back**: every clone that pulls has it. It runs git as you would, with your git's own credentials, and no service's API.
          #|
          #|It answers `{"changed": true, "committed": ["journal/2026/12/felix.kith"], "pulled": 2, "pushed": 1, "left": [{"file": "media/…", "size": 73400320}], "undo": null, "irreversible": "…"}`: the files it committed, how many commits came and went, and the files it left on this machine, larger than `git-limit` ([format](help:format)). With nothing to send, `"changed": false`, whatever it pulled. `--dry-run` checks and answers what would be committed and sent, without asking the upstream: `pulled` is 0.
          #|
          #|## What stops it
          #|
          #|Each stops before anything is pushed:
          #|
          #|- A fault here: nothing is committed.
          #|- `conflict`: someone changed the same lines. The message names the files. Your commit and your files are as they were before the pull.
          #|- A fault that came with the pull, one pushed without the tool: your commit and files are as before the pull too, and the fault's `commit` is the one that brought it.
          #|- `unsaved`: a merge or rebase is not ended, or the pull changes a file that is changed here and is none of the ledger's: the message names it, and nothing is pulled.
          #|- `no_upstream`: the branch has nowhere to send to; the fix gives the lines that set it.
          #|
          #|Killed at any point, run it again: it first puts back what the killed run left, with `--dry-run` too.
        ),
        args=[dry_run],
      )
    Restore =>
      @help.CommandHelp::new(
        "restore",
        group=to_keep,
        text=(
          #|Puts a `.kith` file back as it was before a write: the line a write answers as its `undo`.
          #|
          #|Run it as it was answered, never written by hand. It refuses `changed_since` when the file is no longer as that write left it, so it loses nothing written since; undo the later writes first. git keeps what a file held for two weeks at least. Run `kith-and-kin check` after it: a later record may name what it took away.
          #|
          #|It answers as a write does: `{"changed": true, "files": ["people/li-na.kith"], "record": null, "undo": ["kith-and-kin restore …"]}`, or `"changed": false` when the file is back already.
        ),
        args=[
          @help.Arg::positional(
            "file",
            help="The file, from the ledger's root.",
          ),
          @help.Arg::option(
            "from",
            value_name="BLOB",
            help="What the write left in it: git's name of the content, or `absent`.",
          ),
          @help.Arg::option(
            "to",
            value_name="BLOB",
            help="What it held before: git's name of the content, or `absent` for no file.",
          ),
          dry_run,
        ],
      )
  }
}

///|
/// The binary's manual, assembled from the help written on each type.
fn manual() -> @help.Help[Command] {
  let rule_exit = @core.Refusal::Syntax.exit_code().get()
  @help.Help::new(
    @core.binary,
    text=(
      #|Keeps a team's relationships as plain text in a git repository they share, for an AI agent to read and write: who each person is, what was said, what was promised and where each deal stands.
      #|
      #|The files are the only store, as hledger's journal is: the ledger. You read the chats and write what they came to as records; the tool holds no model. It checks what you write: a quotation must be, character for character, in the message it names.
      #|
      #|Run `kith-and-kin doctor` first, then `kith-and-kin <command> --help` before a command's first run. To begin a ledger: `kith-and-kin init`, then `kith-and-kin member`. To collect WeChat and distil it into records, or to work beside someone who answers people there, follow [round](help:round); to write what a large chat taught as pages by topic, [wiki](help:wiki).
      #|
      #|Every command answers in words on stdout, to be read as they are; with `--json`, one JSON object, for a program. Each command's page gives its answer as that object, whose fields its words hold too, `none` for `null` and for an empty list. Help is Markdown. A refusal in words is an `error:` and a `fix:` line for each fault, every one at once, the `error:` beginning `<file>:<line>:` for a fault in a file; with `--json` it is `{"error": "…", "faults": [{"code": "…", "message": "…", "fix": "…"}]}`, with `file` and `line`. Its exit code, the same either way, is the first fault's: 2 for `usage`, {const:rule_exit} for a rule of the ledger broken, by a file `kith-and-kin check` read or by what a write would leave, and 1 for the rest. Each code is one of:
      #|
      #|{table:refusal}
    ),
    args=[
      @help.Arg::option(
        "dir",
        value_name="PATH",
        env="KITH_DIR",
        help="The ledger's root; else `KITH_DIR`; else the nearest directory, from this one upward, that holds `ledger.kith`.",
      ),
    ],
    commands~,
  )
  .table("refusal", @core.Refusal::all())
  .table("kinds", @kith.Kind::all().map(kind => Form(kind)))
  .constant("rule_exit", rule_exit)
  .constant("account", @service.account_variable)
  .constant("store_key", @service.store_key)
  .constant("store_secret", @service.store_secret)
  .constant("readers", @core.readers)
  .constant("longest", @ledger.longest)
  .constant("glimpses", @service.glimpses)
  .constant("wxread_release", @service.wxread_release)
  .constant("keys_file", @service.keys_file_variable)
  .constant("wrote", wrote)
  .constant("exact", exact)
  .constant("wiki_messages", @ledger.wiki_messages)
  .constant("wiki_senders", @ledger.wiki_senders)
  .constant("wiki_shared", @ledger.wiki_shared)
  .constant(
    "stages",
    @ledger.default_stages.map(stage => "`\{stage}`").join(", "),
  )
  .topic(format_topic)
  .topic(raw_topic)
  .topic(round_topic)
  .topic(wiki_topic)
}
