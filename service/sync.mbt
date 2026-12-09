///|
/// Where a sync keeps the commit it is checking out until it has: the next one
/// takes back what git wrote of it, when both were killed.
let pulled_ref : String = "refs/kith-and-kin/pulled"

///|
/// How many times a push may be overtaken by another member's.
let tries : Int32 = 5

///|
/// Check, commit the ledger's files, take in the upstream's commits under this
/// branch's, check again, push. What is none of the ledger's is never touched,
/// unless a pulled commit changes it.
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
  if !files.is_empty() {
    commit(git, files)
  }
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
        pull(git, branch, theirs, base)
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
/// Takes back a checkout that was killed with its sync, and stops at a rebase
/// or a merge that a person began.
async fn settle(git : Git) -> Unit {
  for
    begun in [
      ("rebase-merge", "rebase"),
      ("rebase-apply", "rebase"),
      ("MERGE_HEAD", "merge"),
      ("CHERRY_PICK_HEAD", "cherry-pick"),
      ("REVERT_HEAD", "revert"),
    ] {
    let (name, what) = begun
    if @fs.exists("\{git.dir}/\{name}") {
      stop(
        Unsaved,
        "a \{what} is begun here and not ended",
        "end it, `git \{what} --continue`, or take it back, `git \{what} --abort`",
      )
    }
  }
  guard git.line(["rev-parse", "--verify", "-q", pulled_ref]) is Some(pulled) else {
    return
  }
  // No file the checkout writes was changed here when it began: one that is
  // gone, or holds what was pulled, is git's doing and not the member's.
  for
    path in git.paths([
      "diff", "--name-only", "--no-renames", "-z", "HEAD", pulled,
    ]) {
    let here = "\{git.root}/\{path}"
    let there = @fs.exists(here)
    let held = git.line(["rev-parse", "--verify", "-q", "HEAD:\{path}"])
    let written = there &&
      git.line(["hash-object", "--", path]) ==
      git.line(["rev-parse", "--verify", "-q", "\{pulled}:\{path}"])
    if held is Some(_) && (written || !there) {
      git.run(["--literal-pathspecs", "checkout", "-q", "HEAD", "--", path])
      |> ignore
    } else if written {
      @fs.remove(here)
    }
  }
  git.run(["update-ref", "-d", pulled_ref]) |> ignore
}

///|
/// The ledger's files that are not committed as they are, and those too large
/// for git.
async fn unsent(git : Git, limit : Int64) -> (Array[String], Array[@core.Left]) {
  let files = []
  let left : Array[@core.Left] = []
  for
    entry in git.paths(["status", "--porcelain", "-uall", "--no-renames", "-z"]) {
    let path = entry[3:].to_owned()
    match @ledger.Place::of(path) {
      None => ()
      Some(Media) if @fs.exists("\{git.root}/\{path}") => {
        let size = @fs.file_size("\{git.root}/\{path}")
        if @ledger.fits_git(size, limit) {
          files.push(path)
        } else {
          left.push({ file: path, size: size.to_double(), })
        }
      }
      // Staged by hand, then deleted: there is nothing to send.
      Some(_) => if !entry.has_prefix("AD") { files.push(path) }
    }
  }
  (files, left)
}

///|
/// Commits `files` as they are, and nothing else, staged or not.
async fn commit(git : Git, files : Array[String]) -> Unit {
  let named = async fn(args : Array[String]) {
    git.run(
      [
        "--literal-pathspecs", ..args, "--pathspec-from-file=-", "--pathspec-file-nul",
      ],
      input=files.join("\u0000"),
    )
    |> ignore
  }
  let what = if files is [file] { file } else { "\{files.length()} files" }
  named(["add", "-A"])
  named(["commit", "-q", "--only", "-m", "Ledger: \{what}"])
}

///|
/// Runs `body` in a worktree of the tool's own at this branch's commit, where git
/// may rebase and the ledger be read with the member's branch, index and files
/// untouched. It holds no media, which may be large and which nothing there
/// reads. One that a killed sync left is made again.
async fn[T] apart(git : Git, body : async (Git) -> T) -> T {
  let root = "\{git.dir}/\{@core.binary}.pulled"
  if @fs.exists(root) {
    @fs.remove(root, recursive=true)
  }
  git.run([
    "worktree", "add", "-q", "-f", "-f", "--no-checkout", "--detach", root, "HEAD",
  ])
  |> ignore
  defer @async.protect_from_cancel(() => {
    git.ask(["worktree", "remove", "--force", root]) |> ignore
  })
  let apart = Git::at(root)
  @fs.mkdir("\{apart.dir}/info", recursive=true)
  @fs.write_text(
    "\{apart.dir}/info/sparse-checkout",
    "/*\n!/media/\n",
    create_mode=CreateOrTruncate,
  )
  body(apart)
}

///|
/// git's options in such a worktree: its files are those listed, and neither the
/// member's hooks nor their other branches have a part in it.
let sparse : Array[String] = [
  "-c", "core.sparseCheckout=true", "-c", "core.hooksPath=/dev/null", "-c", "rebase.updateRefs=false",
]

///|
/// Takes `theirs` in under this branch's commits: checks the whole ledger as
/// that leaves it, its raw files held to `base`, what the two shared before,
/// and only then checks it out. Stopped by a conflict, a fault or a file changed
/// here that it would write, it leaves the branch and every file as they were.
async fn pull(
  git : Git,
  branch : String,
  theirs : String,
  base : String?,
) -> Unit {
  let pulled = apart(git, apart => {
    apart.run([..sparse, "reset", "-q", "--hard"]) |> ignore
    let rebase = apart.ask([..sparse, "rebase", "-q", theirs])
    if rebase.code != 0 {
      let files = apart.paths(["diff", "--name-only", "--diff-filter=U", "-z"])
      if files.is_empty() {
        stop(
          GitFailed,
          "`git rebase` failed: \{rebase.err.trim()}",
          "do what git says, then run `\{@core.binary} sync` again",
        )
      }
      stop(
        Conflict,
        "the pull stopped: \{files.map(file => "`\{file}`").join(", ")} changed there and here",
        "run `git pull --rebase --autostash`, settle the conflict in the files, `git add` them and `git rebase --continue`, then run `\{@core.binary} sync`",
      )
    }
    let pulled = apart.run(["rev-parse", "HEAD"]).trim().to_owned()
    (checked(apart, base) |> ignore) catch {
      Stop(Refused(faults~, ..)) => {
        let range = match base {
          Some(base) => "\{base}..\{theirs}"
          None => theirs
        }
        raise Stop(
          @core.Answer::faults(
            [
              for fault in faults => brought(git, fault, pulled, range)
            ],
          ),
        )
      }
      error => raise error
    }
    pulled
  })
  git.run(["update-ref", pulled_ref, pulled]) |> ignore
  // What is changed here and not by the pull, staged or not, git carries over.
  let moved = git.ask(["checkout", "-q", "--no-track", "-B", branch, pulled])
  git.run(["update-ref", "-d", pulled_ref]) |> ignore
  if moved.code != 0 {
    stop(
      Unsaved,
      "the pull changes a file that is changed here: \{moved.err.trim()}",
      "commit each file it names yourself, `git commit <file>`, or put it back, `git restore --staged --worktree <file>`, then run `\{@core.binary} sync`",
    )
  }
}

///|
/// The fault with the pulled commit that brought it: the one its line is
/// from, or else the last of `range` that changed its file or the other file
/// it is about.
async fn brought(
  git : Git,
  fault : @core.Fault,
  pulled : String,
  range : String,
) -> @core.Fault {
  guard fault.at is Some(at) else { fault }
  let line = "\{at.line},\{at.line}"
  let blamed = git
    .line(["blame", "--porcelain", "-L", line, pulled, "--", at.file])
    .map(text => text.split(" ").next().unwrap().to_owned())
  let commits = git.run(["rev-list", range]).split("\n")
  let commit = match blamed {
    Some(commit) if commits.any(one => one == commit) => Some(commit)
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
    "take the commit back for everyone, `git pull --rebase --autostash && git revert \{commit} && git push`, or ask its author to; then run `\{@core.binary} sync`"
  } else {
    "run `git pull --rebase --autostash`, then \{fault.fix}, or take the commit back, `git revert \{commit}`; then run `\{@core.binary} sync`"
  }
  { ..fault, fix, at: Some({ ..at, commit: Some(commit), }), }
}
