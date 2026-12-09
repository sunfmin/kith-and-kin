// The one place that builds git's command lines.

///|
/// A command stopped, and the answer that says why.
priv suberror Stop {
  Stop(@core.Answer)
}

///|
/// Stops with a refusal.
fn[T] stop(
  code : @core.Refusal,
  message : String,
  fix : String,
) -> T raise Stop {
  raise Stop(@core.Answer::refuse(code, message, fix))
}

///|
/// The git repository whose top is the ledger's root.
priv struct Git {
  root : String
  /// git's own directory, where the tool's lock is.
  dir : String
}

///|
/// What a program answered.
priv struct Ran {
  code : Int32
  out : String
  err : String
}

///|
/// Runs git in `root`, `input` on its stdin. It never asks: no prompt, no
/// editor. The reflog names what it did as the tool's.
async fn git_in(
  root : String,
  args : Array[String],
  input? : String,
  env~ : Map[String, String] = Map([]),
) -> Ran {
  let all = {
    "GIT_TERMINAL_PROMPT": "0",
    "GIT_EDITOR": "true",
    "LC_ALL": "C",
    "GIT_REFLOG_ACTION": @core.binary,
  }
  for name, value in env {
    all[name] = value
  }
  run("git", args, input?, cwd=root, env=all) catch {
    error if @async.is_being_cancelled() => raise error
    error => stop(NoGit, "git does not run: \{error}", "install git")
  }
}

///|
/// Runs a program to its end, `input` on its stdin.
async fn run(
  program : String,
  args : Array[String],
  input~ : String = "",
  cwd? : StringView,
  env~ : Map[String, String] = Map([]),
) -> Ran {
  let mut answer : Ran = { code: 0, out: "", err: "", }
  @async.with_task_group(group => {
    let (stdin, feed) = @process.write_to_process()
    group.spawn_bg(allow_failure=true, () => {
      defer feed.close()
      feed.write(@utf8.encode(input))
    })
    let ran = @process.run(
      program,
      args,
      cwd?,
      stdin=Shared(stdin),
      stdout=Collect,
      stderr=Collect,
      extra_env=env,
      accepted_exit_code=_ => true,
    )
    answer = {
      code: ran.exit_code,
      out: @utf8.decode_lossy(ran.stdout_binary()),
      err: @utf8.decode_lossy(ran.stderr_binary()),
    }
  })
  answer
}

///|
/// The repository whose top is `root`.
async fn Git::at(root : String) -> Git {
  let ran = git_in(root, ["rev-parse", "--absolute-git-dir", "--show-prefix"])
  guard ran.code == 0 && ran.out.split("\n").to_array() is [dir, "", ..] else {
    stop(
      NoGit,
      "`\{root}` is not the top of a git repository",
      "run `git init` there, or clone the team's ledger",
    )
  }
  { root, dir: dir.to_owned(), }
}

///|
/// Runs `body` while no other command holds `what` of the ledger.
async fn[T] Git::alone(self : Git, what : String, body : async () -> T) -> T {
  let lock = @fs.open(
    "\{self.dir}/\{@core.binary}.\{what}.lock",
    mode=ReadWrite,
    create_mode=OpenOrCreate,
  )
  defer lock.close()
  lock.lock(Exclusive)
  body()
}

///|
/// What git answers `args`, whatever its exit code.
async fn Git::ask(self : Git, args : Array[String]) -> Ran {
  git_in(self.root, args)
}

///|
/// What git prints for `args`, which must succeed.
async fn Git::run(
  self : Git,
  args : Array[String],
  input? : String,
  env? : Map[String, String],
) -> String {
  let ran = git_in(self.root, args, input?, env?)
  if ran.code != 0 {
    stop(
      GitFailed,
      "`git \{args.join(" ")}` failed: \{ran.err.trim()}",
      "do what git says, then run this again",
    )
  }
  ran.out
}

///|
/// The one line git prints for `args`; none when it fails or prints nothing.
async fn Git::line(self : Git, args : Array[String]) -> String? {
  let ran = self.ask(args)
  let line = ran.out.trim().to_owned()
  if ran.code == 0 && line != "" {
    Some(line)
  } else {
    None
  }
}

///|
/// The paths git prints for `args`, which make it end each with a NUL.
async fn Git::paths(self : Git, args : Array[String]) -> Array[String] {
  [
    for path in self.run(args).split("\u0000") if path != "" => path.to_owned()
  ]
}

///|
/// The git email of whoever runs the tool here.
async fn Git::email(self : Git) -> String? {
  self.line(["config", "user.email"])
}

///|
/// The last commit this clone and its upstream share; none before the first
/// is pushed or pulled.
async fn Git::shared(self : Git) -> String? {
  self.line(["merge-base", "HEAD", "@{upstream}"])
}

///|
/// What the commit `base` holds of each raw file it has that is not the same
/// in the commit `at`, or without one in the files here.
async fn Git::raw_at(
  self : Git,
  base : String?,
  at? : String,
) -> Array[@ledger.Text] {
  guard base is Some(base) else { [] }
  let changed = self.paths(
    [
      "diff",
      "--name-only",
      "--no-renames",
      "--diff-filter=MDT",
      "-z",
      base,
      ..at.iter(),
      "--",
      "raw",
    ],
  )
  [
    for path in changed => (path, self.run(["show", "\{base}:\{path}"]))
  ]
}

///|
/// Writes the ledger's files of text, as the commit `at` has them, under a
/// directory of git's own, and answers it. Neither the index nor a file of the
/// member's is touched.
async fn Git::write_out(self : Git, at : String) -> String {
  let dir = "\{self.dir}/\{@core.binary}.pulled"
  if @fs.exists(dir) {
    @fs.remove(dir, recursive=true)
  }
  @fs.mkdir(dir)
  let env = { "GIT_INDEX_FILE": "\{dir}/index" }
  self.run(["read-tree", at], env~) |> ignore
  let files = [
    for path in self.paths(["ls-tree", "-r", "-z", "--name-only", at]) if path ==
    @ledger.config_path ||
    @ledger.directories.any(top => top != "media" && path.has_prefix("\{top}/")) =>
      path
  ]
  self.run(
    ["checkout-index", "-q", "-z", "--stdin", "--prefix=\{dir}/"],
    input=files.join("\u0000"),
    env~,
  )
  |> ignore
  dir
}

///|
/// What names `text`'s content in git, `absent` for no file; `keep` has git
/// keep it, to be put back by `restore`.
async fn Git::blob(self : Git, text : String?, keep~ : Bool) -> String {
  guard text is Some(text) else { absent }
  let args = ["hash-object", "--stdin"]
  if keep {
    args.push("-w")
  }
  self.run(args, input=text).trim().to_owned()
}

///|
/// What `restore` calls the content of a file that is not there.
let absent : String = "absent"
