///|
/// Where a sync keeps the commit it started from until what it pulled is
/// checked, so that the next one takes back what a killed one left.
let before_ref : String = "refs/kith-and-kin/before-sync"

///|
/// How many times a push may be overtaken by another member's.
let tries : Int32 = 5

///|
/// Check, commit, pull with rebase, check again, push. A conflict or
/// a fault that is pulled leaves the branch and the files as the commit left them.
async fn sync(git : Git, dry_run : Bool) -> @core.Answer {
  settle(git)
  guard git.line(["symbolic-ref", "--short", "-q", "HEAD"]) is Some(branch) else {
    stop(NoUpstream, "no branch is checked out", "run `git switch <branch>`")
  }
  guard git.line(["config", "branch.\{branch}.remote"]) is Some(remote) &&
    git.line(["config", "branch.\{branch}.merge"]) is Some(target) else {
    stop(
      NoUpstream,
      "the branch `\{branch}` has no upstream",
      "run `git remote add origin <url>` if there is no remote, then `git config branch.\{branch}.remote origin && git config branch.\{branch}.merge refs/heads/\{branch}`",
    )
  }
  let ledger = checked(git, git.shared())
  let (files, left) = unsent(git, ledger.git_limit())
  if dry_run {
    let ahead = ahead(git, upstream(git)) +
      (if files.is_empty() { 0 } else { 1 })
    return synced(files, 0, ahead, left)
  }
  // A file too large may have been staged by hand.
  git.run(["reset", "-q"]) |> ignore
  if !files.is_empty() {
    git.run(
      [
        "--literal-pathspecs", "add", "-A", "--pathspec-from-file=-", "--pathspec-file-nul",
      ],
      input=files.join("\u0000"),
    )
    |> ignore
    let what = if files is [file] { file } else { "\{files.length()} files" }
    git.run(["commit", "-q", "-m", "Ledger: \{what}"]) |> ignore
  }
  let start = git.run(["rev-parse", "HEAD"]).trim().to_owned()
  let mut base = None
  let mut pulled = 0
  for attempt = 1; ; attempt = attempt + 1 {
    git.run(["fetch", "-q", remote]) |> ignore
    let theirs = upstream(git)
    if attempt == 1 {
      base = git.shared()
    }
    if theirs is Some(theirs) {
      let behind = count(git, "HEAD..\{theirs}")
      if behind > 0 {
        pull(git, theirs, start, base)
        pulled += behind
      }
    }
    let ahead = ahead(git, theirs)
    if ahead == 0 {
      return synced(files, pulled, 0, left)
    }
    let push = git.ask(["push", "-q", remote, "HEAD:\{target}"])
    if push.code == 0 {
      return synced(files, pulled, ahead, left)
    }
    // Overtaken by another push, or refused: the upstream says which.
    git.run(["fetch", "-q", remote]) |> ignore
    if upstream(git) == theirs || attempt == tries {
      stop(
        GitFailed,
        "the push to `\{remote}` failed: \{push.err.trim()}",
        "do what git says, then run `\{@core.binary} sync` again: what was committed is kept",
      )
    }
  }
}

///|
fn synced(
  files : Array[String],
  pulled : Int32,
  pushed : Int32,
  left : Array[@core.Left],
) -> @core.Answer {
  Synced(
    files=FixedArray::from_array(files),
    pulled~,
    pushed~,
    left=FixedArray::from_array(left),
  )
}

///|
/// The upstream's commit as it was last fetched; none when it has no commit.
async fn upstream(git : Git) -> String? {
  git.line(["rev-parse", "--verify", "-q", "@{upstream}"])
}

///|
async fn count(git : Git, range : String) -> Int32 {
  let count = git.run(["rev-list", "--count", range]).trim()
  @string.parse_int(count) catch {
    _ => 0
  }
}

///|
/// How many commits `theirs` lacks of this branch's.
async fn ahead(git : Git, theirs : String?) -> Int32 {
  match theirs {
    Some(theirs) => count(git, "\{theirs}..HEAD")
    None if git.line(["rev-parse", "--verify", "-q", "HEAD"]) is None => 0
    None => count(git, "HEAD")
  }
}

///|
/// Takes back the pull of a sync that was killed before it was checked, and
/// stops at a rebase or a merge that a person began.
async fn settle(git : Git) -> Unit {
  let there = async fn(name) { @fs.exists("\{git.dir}/\{name}") }
  let before = git.line(["rev-parse", "--verify", "-q", before_ref])
  if before is Some(before) {
    if there("rebase-merge/orig-head") {
      let began = @fs.read_text("\{git.dir}/rebase-merge/orig-head").trim()
      if began == before {
        git.run(["rebase", "--abort"]) |> ignore
      }
    } else if git.line(["reflog", "-1", "--format=%gs"]) is Some(last) &&
      last.has_prefix(@core.binary) {
      // Nobody but a sync moved the branch last.
      git.run(["reset", "-q", "--keep", before]) |> ignore
    }
  }
  for
    begun in [
      ("rebase-merge", "rebase"),
      ("rebase-apply", "rebase"),
      ("MERGE_HEAD", "merge"),
      ("CHERRY_PICK_HEAD", "cherry-pick"),
      ("REVERT_HEAD", "revert"),
    ] {
    let (name, what) = begun
    if there(name) {
      stop(
        Unsaved,
        "a \{what} is begun here and not ended",
        "end it, `git \{what} --continue`, or take it back, `git \{what} --abort`",
      )
    }
  }
  if before is Some(_) {
    git.run(["update-ref", "-d", before_ref]) |> ignore
  }
}

///|
/// The ledger's files that are not committed as they are, and those too large
/// for git; stops when a tracked file that is not the ledger's is changed,
/// which a rebase would refuse.
async fn unsent(git : Git, limit : Int64) -> (Array[String], Array[@core.Left]) {
  let files = []
  let left : Array[@core.Left] = []
  let others = []
  for
    entry in git.paths(["status", "--porcelain", "-uall", "--no-renames", "-z"]) {
    let path = entry[3:].to_owned()
    match @ledger.Place::of(path) {
      None => if !entry.has_prefix("??") { others.push(path) }
      Some(Media) if @fs.exists("\{git.root}/\{path}") => {
        let size = @fs.file_size("\{git.root}/\{path}")
        if @ledger.fits_git(size, limit) {
          files.push(path)
        } else {
          left.push({ file: path, size: size.to_double(), })
        }
      }
      Some(_) => files.push(path)
    }
  }
  if !others.is_empty() {
    let names = others.map(path => "`\{path}`").join(", ")
    stop(
      Unsaved,
      "\{names} changed, and the ledger keeps no such file",
      "commit it yourself, `git commit`, or put it back, `git restore --staged --worktree <file>`",
    )
  }
  (files, left)
}

///|
/// Rebases this branch onto `theirs` and checks the whole ledger again, its
/// raw files held to `base`, what the two shared before. Stops at a conflict
/// or a fault with the branch and the files back at `start`.
async fn pull(
  git : Git,
  theirs : String,
  start : String,
  base : String?,
) -> Unit {
  git.run(["update-ref", before_ref, start]) |> ignore
  let back = async fn() {
    git.run(["reset", "-q", "--keep", start]) |> ignore
    git.run(["update-ref", "-d", before_ref]) |> ignore
  }
  let rebase = git.ask([
    "-c", "rebase.autoStash=false", "-c", "rebase.updateRefs=false", "rebase", "-q",
    theirs,
  ])
  if rebase.code != 0 {
    let files = git.paths(["diff", "--name-only", "--diff-filter=U", "-z"])
    git.ask(["rebase", "--abort"]) |> ignore
    back()
    let what = if files.is_empty() {
      rebase.err.trim().to_owned()
    } else {
      files.map(file => "`\{file}`").join(", ") + " changed there and here"
    }
    stop(
      Conflict,
      "the pull stopped: \{what}",
      "run `git pull --rebase`, settle the conflict in the files, `git add` them and `git rebase --continue`, then run `\{@core.binary} sync`",
    )
  }
  (checked(git, base) |> ignore) catch {
    Stop(Refused(faults~, ..)) => {
      let range = match base {
        Some(base) => "\{base}..\{theirs}"
        None => theirs
      }
      let brought = [ for fault in faults => brought(git, fault, range) ]
      back()
      raise Stop(@core.Answer::faults(brought))
    }
    error => {
      back()
      raise error
    }
  }
  git.run(["update-ref", "-d", before_ref]) |> ignore
}

///|
/// The fault with the pulled commit that brought it: the one its line is
/// from, or else the last of `range` that changed its file or the other file
/// it is about.
async fn brought(git : Git, fault : @core.Fault, range : String) -> @core.Fault {
  guard fault.at is Some(at) else { fault }
  let line = "\{at.line},\{at.line}"
  let blamed = git
    .line(["blame", "--porcelain", "-L", line, "HEAD", "--", at.file])
    .map(text => text.split(" ").next().unwrap().to_owned())
  let pulled = git.run(["rev-list", range]).split("\n")
  let commit = match blamed {
    Some(commit) if pulled.any(one => one == commit) => Some(commit)
    _ => {
      let last = async fn(path) {
        git.line(["log", "-1", "--format=%H", range, "--", path])
      }
      match last(at.file) {
        Some(commit) => Some(commit)
        None =>
          match at.also {
            Some(also) => last(also)
            None => None
          }
      }
    }
  }
  guard commit is Some(commit) else { fault }
  // A raw file only grows, so `sync` would refuse what mends one.
  let fix = if @ledger.Place::of(at.file) is Some(Raw(_, _)) {
    "take the commit back for everyone, `git pull --rebase && git revert \{commit} && git push`, or ask its author to; then run `\{@core.binary} sync`"
  } else {
    "run `git pull --rebase`, then \{fault.fix}, or take the commit back, `git revert \{commit}`; then run `\{@core.binary} sync`"
  }
  { ..fault, fix, at: Some({ ..at, commit: Some(commit), }), }
}
