///|
/// Answers every command: the one function the binary carries a `Request` to.
/// It reads this machine's ledger, at `dir` when given, else the nearest
/// upward from the directory it runs in, and holds nothing after.
pub async fn handle(request : @core.Request, dir~ : String?) -> @core.Answer {
  answer(request, dir) catch {
    Stop(answer) => answer
    error if @async.is_being_cancelled() => raise error
    error =>
      @core.Answer::refuse(
        GitFailed,
        "a file could not be read or written: \{error}",
        "check the ledger's directory is there and writable, then run this again",
      )
  }
}

///|
async fn answer(request : @core.Request, dir : String?) -> @core.Answer {
  match request {
    Doctor => doctor(dir)
    Init(stages~, dry_run~) => init_(dir.unwrap_or("."), stages, dry_run)
    Write(draft, dry_run~) => alone(dir, git => write(git, draft, dry_run))
    Fmt(dry_run~) =>
      alone(dir, git => {
        match @ledger.layout(files(git.root, _ => false)) {
          Ok(written) => leave(git, written, dry_run)
          Err(faults) => @core.Answer::faults(faults)
        }
      })
    Restore(file~, from~, to~, dry_run~) =>
      alone(dir, git => restore(git, file, from, to, dry_run))
    Sync(dry_run~) => alone(dir, git => sync(git, dry_run))
    Check => {
      let git = Git::at(root(dir))
      let ledger = checked(git, git.shared())
      let (records, messages) = ledger.counts()
      Checked(records~, messages~)
    }
    Show(id~, limit~) => whole(dir).show(now(), id, limit)
    List(kind~, stage~, fields~) => whole(dir).list(kind, stage.value, fields)
    Promises(overdue~, by~, date~) =>
      whole(dir).promises(asked(date), overdue~, by=by.value)
    Quiet(days~, date~) => whole(dir).quiet(asked(date).day, days)
    Search(text~, limit~) => whole(dir).search(text, limit)
    Fetch(again~, whole~, dry_run~) =>
      fetch(dir, if whole { None } else { Some(again) }, dry_run)
    Candidates(limit~) => candidates(dir, limit)
    Glance(chat~) => glance(dir, chat)
    Wait(still~, timeout~, next~) => wait(dir, still, timeout, next)
    Missing => {
      let git = Git::at(root(dir))
      let ledger = whole(dir)
      ledger.missing(writer(git, ledger), here=media(git))
    }
    Offload(dry_run~) => offload(dir, dry_run)
    File(source~, file=wanted, out~, raw~) =>
      file(dir, source, wanted.value, out, raw)
    Untranscribed => {
      let ledger = whole(dir)
      ledger.untranscribed(writer(Git::at(root(dir)), ledger))
    }
    Transcript(source~, text~, by~, dry_run~) =>
      transcript(dir, source, { text, by, }, dry_run)
    Pending(chat~, limit~) => {
      let only = chat.value.map(text => @kith.Chat::parse(text))
      if only is Some(None) {
        return @core.Answer::usage("`--chat` takes `<channel>:<member>/<chat>`")
      }
      whole(dir).pending(only.unwrap_or(None), limit)
    }
  }
}

///|
/// The directory above `path`, or `None` at the filesystem root, handling both
/// POSIX `/` and Windows `\` separators.
fn parent_dir(path : String) -> String? {
  let len = path.length()
  if len == 0 || path == "/" {
    return None
  }
  if len == 3 && path[1] == ':' && (path[2] == '/' || path[2] == '\\') {
    return None
  }
  let slash = path.rev_find("/")
  let backslash = path.rev_find("\\")
  let sep = match (slash, backslash) {
    (Some(a), Some(b)) => Some(if a > b { a } else { b })
    (Some(a), None) => Some(a)
    (None, Some(b)) => Some(b)
    (None, None) => None
  }
  match sep {
    None => None
    Some(0) => Some("/")
    Some(2) if path[1] == ':' => Some(path[:3].to_owned())
    Some(end) => Some(path[:end].to_owned())
  }
}

///|
/// The ledger's root, an absolute path.
async fn root(dir : String?) -> String {
  let marked = async fn(dir : String) {
    let sep = if dir.has_suffix("/") || dir.has_suffix("\\") { "" } else { "/" }
    @fs.exists("\{dir}\{sep}\{@ledger.config_path}")
  }
  let fix = "run this in the ledger, give its root with `--dir`, or make one: `\{@core.binary} init`"
  match dir {
    Some(dir) if marked(dir) => @fs.realpath(dir)
    Some(dir) =>
      stop(NoLedger, "`\{dir}` holds no `\{@ledger.config_path}`", fix)
    None => {
      let here = @fs.realpath(".")
      let mut at = here
      while !marked(at) {
        guard parent_dir(at) is Some(up) else {
          stop(
            NoLedger,
            "no directory from `\{here}` upward holds `\{@ledger.config_path}`",
            fix,
          )
        }
        at = up
      }
      at
    }
  }
}

///|
/// Runs `body` on the ledger while no other write or sync of it runs.
async fn alone(
  dir : String?,
  body : async (Git) -> @core.Answer,
) -> @core.Answer {
  let git = Git::at(root(dir))
  git.alone("write", () => body(git))
}

///|
/// The member running the tool; stops when it is none.
async fn writer(git : Git, ledger : @ledger.Ledger) -> @kith.Id {
  match git.email().bind(email => ledger.who(email)) {
    Some(who) => who
    None => raise Stop(@core.Answer::faults([@ledger.no_member]))
  }
}

///|
/// The text of the ledger's `.kith` files, of the wiki's pages, and of the raw
/// files whose directory `raw` takes.
async fn files(root : String, raw : (String) -> Bool) -> Array[@ledger.Text] {
  let texts = []
  async fn read(path : String) {
    let text = @fs.read_text("\{root}/\{path}") catch {
      error if @async.is_being_cancelled() => raise error
      error =>
        stop(
          GitFailed,
          "`\{path}` cannot be read: \{error}",
          "make it a file of UTF-8 text this user can read",
        )
    }
    texts.push((path, text))
  }

  async fn walk(dir : String, wanted : (String) -> Bool) {
    for name in @fs.readdir("\{root}/\{dir}", include_hidden=false, sort=true) {
      let path = "\{dir}/\{name}"
      if @fs.kind("\{root}/\{path}") is Directory {
        walk(path, wanted)
      } else if wanted(path) {
        read(path)
      }
    }
  }

  read(@ledger.config_path)
  for dir in @ledger.directories {
    guard dir != "media" && @fs.exists("\{root}/\{dir}") else { continue }
    walk(dir, path => {
      if dir == "raw" {
        path.rev_split_once("/") is Some((dir, _)) && raw(dir.to_owned())
      } else if dir == @ledger.wiki {
        @ledger.Place::of(path) is Some(Wiki)
      } else {
        path.has_suffix(".kith")
      }
    })
  }
  texts
}

///|
/// The whole ledger, for a query: its faults are `check`'s to name.
async fn whole(dir : String?) -> @ledger.Ledger {
  @ledger.Ledger::read(files(root(dir), _ => true))
}

///|
/// The whole ledger, every rule kept, its raw files held to what the commit
/// `base` has of them; stops with its faults.
async fn checked(git : Git, base : String?) -> @ledger.Ledger {
  let pushed = git.raw_at(base)
  let ledger = @ledger.Ledger::read(files(git.root, _ => true), pushed~)
  match ledger.faults() {
    [] => ledger
    faults => raise Stop(@core.Answer::faults(faults))
  }
}

///|
/// How many seconds the clocks here are ahead of UTC: core's knows UTC alone.
fn zone() -> Int32 {
  utc_offset_at((@env.now() / 1000UL).reinterpret_as_int64())
}

///|
/// This moment, where clocks are `zone` ahead of UTC.
fn clock(zone : Int32) -> @kith.Now {
  @kith.Now::at((@env.now() / 1000UL).reinterpret_as_int64(), zone~)
}

///|
/// This moment, here.
fn now() -> @kith.Now {
  clock(zone())
}

///|
/// The moment the day a command was given begins here, else this one.
fn asked(date : @core.Optional[String]) -> @kith.Now raise Stop {
  match date.value {
    None => now()
    Some(text) =>
      match @kith.Date::parse(text) {
        Some(day) => {
          let (_, second) = @kith.instant(midnight(day)).unwrap()
          { second, day, }
        }
        None =>
          raise Stop(
            @core.Answer::usage("`--date` takes `YYYY-MM-DD`, not `\{text}`"),
          )
      }
  }
}

///|
async fn doctor(dir : String?) -> @core.Answer {
  let findings : Array[@core.Finding] = []
  let mut ledger = None
  let mut who = None
  // Each step of `steps` needs the one before it: its first refusal is the
  // finding.
  let finds = async fn(steps : async () -> Unit) {
    steps() catch {
      Stop(Refused(faults~, ..)) =>
        for fault in faults {
          findings.push({ finding: fault.message, fix: fault.fix, })
        }
      error => raise error
    }
  }
  finds(() => {
    git_in(".", ["--version"]) |> ignore
    let root = root(dir)
    ledger = Some(root)
    let git = Git::at(root)
    let email = git.email()
    let read = @ledger.Ledger::read(files(root, _ => false))
    who = email.bind(email => read.who(email))
    if who is None {
      findings.push({
        finding: match email {
          Some(email) => "the git email here, `\{email}`, is no member's"
          None => "git has no email here"
        },
        fix: "run `\{@core.binary} member <id> --name <name> --email <email>`, or set the email a member has: `git config user.email <email>`",
      })
    }
    if Store::of(read) is Some(store) {
      store.answers()
    }
  })
  finds(() => findings.append(wechat_findings()))
  Doctor(
    ledger={ value: ledger, },
    who={ value: who.map(id => "\{id}"), },
    keys={ value: keys_source(), },
    findings=FixedArray::from_array(findings),
  )
}

///|
/// Makes a ledger in `dir`, and a git repository there when it is not the top
/// of one.
async fn init_(
  dir : String,
  stages : FixedArray[String],
  dry_run : Bool,
) -> @core.Answer {
  let config = "\{dir}/\{@ledger.config_path}"
  let made = []
  let there = @fs.exists(config)
  if there && stages.length() > 0 {
    let text = (@ledger.config_path, @fs.read_text(config))
    if !@ledger.Ledger::read([text]).has_stages(stages) {
      stop(
        LedgerThere,
        "`\{dir}` is a ledger already, with other stages",
        "edit the `stage` fields of its `\{@ledger.config_path}`, then run `\{@core.binary} check`",
      )
    }
  }
  let stages = if stages.length() > 0 {
    stages
  } else {
    FixedArray::from_array(@ledger.default_stages)
  }
  let text = match @ledger.config(stages) {
    Ok(text) => text
    Err(faults) => raise Stop(@core.Answer::faults(faults))
  }
  if !@fs.exists("\{dir}/.git") {
    made.push(".git")
    if !dry_run {
      @fs.mkdir(dir, recursive=true, allow_existing=true)
      let ran = git_in(dir, ["init", "-q", "-b", "main"])
      if ran.code != 0 {
        stop(GitFailed, "`git init` failed: \{ran.err}", "do what git says")
      }
    }
  }
  if !there {
    made.push(@ledger.config_path)
    if !dry_run {
      save(config, text)
    }
  }
  Made(
    ledger=if @fs.exists(dir) { @fs.realpath(dir) } else { dir },
    files=FixedArray::from_array(made),
  )
}

///|
/// Writes `text` to `path` whole: a kill leaves the old file or the new.
async fn save(path : String, text : String) -> Unit {
  let (dir, name) = path.rev_split_once("/").unwrap_or((".", path))
  @fs.mkdir(dir, recursive=true, allow_existing=true)
  let beside = "\{dir}/.\{name}.tmp"
  @fs.write_text(beside, text, create_mode=CreateOrTruncate, sync=Full)
  @fs.rename(beside, path, replace=true)
}

///|
async fn write(git : Git, draft : @core.Draft, dry_run : Bool) -> @core.Answer {
  let chats = @ledger.chats(draft).map(chat => @ledger.raw_path(chat))
  let files = files(git.root, dir => chats.contains(dir))
  match @ledger.write(files, draft, email=git.email(), today=now().day) {
    Err(faults) => @core.Answer::faults(faults)
    Ok(written) => {
      let readers = if draft is Collect(..) {
        Some(@core.readers)
      } else {
        None
      }
      leave(git, [written], dry_run, readers?)
    }
  }
}

///|
/// Leaves each file as it was decided, and answers the lines that put them
/// back, git keeping what they held.
async fn leave(
  git : Git,
  written : Array[@ledger.Written],
  dry_run : Bool,
  readers? : String,
) -> @core.Answer {
  let files = []
  let undo = []
  for file in written {
    guard file.before != Some(file.after) else { continue }
    let before = git.blob(file.before, keep=!dry_run)
    let after = git.blob(Some(file.after), keep=false)
    files.push(file.path)
    undo.push(git.restores(file.path, from=after, to=before))
    if !dry_run {
      save("\{git.root}/\{file.path}", file.after)
    }
  }
  let record = if written is [file] && file.record != "" {
    Some(file.record)
  } else {
    None
  }
  Wrote(
    files=FixedArray::from_array(files),
    record={ value: record, },
    undo=FixedArray::from_array(undo),
    readers={ value: readers, },
  )
}

///|
/// The line that puts `file` back from the blob `from` to the blob `to`.
fn Git::restores(
  self : Git,
  file : String,
  from~ : String,
  to~ : String,
) -> String {
  let root = self.root.replace_all(old="'", new="'\\''")
  "\{@core.binary} restore \{file} --from \{from} --to \{to} --dir '\{root}'"
}

///|
async fn restore(
  git : Git,
  file : String,
  from : String,
  to : String,
  dry_run : Bool,
) -> @core.Answer {
  guard @ledger.Place::of(file) is Some(Config | Profile(_, _) | Journal(_, _)) else {
    return @core.Answer::usage("`\{file}` is no `.kith` file of the ledger")
  }
  let path = "\{git.root}/\{file}"
  let held = if @fs.exists(path) { Some(@fs.read_text(path)) } else { None }
  let now = git.blob(held, keep=!dry_run)
  let mut files = []
  let mut undo = []
  if now != to {
    if now != from {
      stop(
        ChangedSince,
        "`\{file}` changed since the write this takes back",
        "edit the file by hand, then run `\{@core.binary} check`",
      )
    }
    let text = if to == absent {
      None
    } else if to.all(c => c is ('0'..<='9' | 'a'..<='f')) {
      Some(git.run(["cat-file", "blob", to]))
    } else {
      return @core.Answer::usage("`--to` takes a blob's hash or `\{absent}`")
    }
    files = [file]
    undo = [git.restores(file, from=to, to=now)]
    if !dry_run {
      match text {
        Some(text) => save(path, text)
        None => @fs.remove(path)
      }
    }
  }
  Wrote(
    files=FixedArray::from_array(files),
    record={ value: None, },
    undo=FixedArray::from_array(undo),
    readers={ value: None, },
  )
}
