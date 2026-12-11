///|
/// One member's clone, and the real binary run in it, apart from this
/// machine's own git configuration.
priv struct Clone {
  exe : String
  dir : String
  env : Map[String, String]
}

///|
let apart : Map[String, String] = {
  "GIT_CONFIG_GLOBAL": "/dev/null",
  "GIT_CONFIG_NOSYSTEM": "1",
  "KITH_DIR": "",
}

///|
/// What `exe` answers in the clone: its exit code and stdout.
async fn Clone::spawn(
  self : Clone,
  exe : String,
  args : Array[String],
) -> (Int32, String) {
  let ran = @process.run(
    exe,
    args,
    cwd=self.dir,
    extra_env=self.env,
    stdin=Empty,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  (ran.exit_code, ran.stdout_text())
}

///|
/// What git prints in the clone; it must succeed.
async fn Clone::git(self : Clone, args : Array[String]) -> String {
  let (code, out) = self.spawn("git", args)
  assert_eq(code, 0, msg="git \{args.join(" ")}: \{out}")
  out.trim().to_owned()
}

///|
/// The answer to a command that must succeed.
async fn Clone::ok(self : Clone, args : Array[String]) -> Json {
  let (code, out) = self.spawn(self.exe, args)
  assert_eq(code, 0, msg="\{args.join(" ")}: \{out}")
  @json.parse(out)
}

///|
/// The one fault of a command that must be refused.
async fn Clone::refused(self : Clone, args : Array[String]) -> @core.Fault {
  let (code, out) = self.spawn(self.exe, args)
  assert_true(code != 0, msg="\{args.join(" ")}: \{out}")
  let answer : @core.Answer = @json.from_json(@json.parse(out))
  guard answer is Refused(faults~, ..) && faults.length() == 1 else {
    fail("not one fault: \{out}")
  }
  assert_true(faults[0].fix != "")
  faults[0]
}

///|
async fn Clone::read(self : Clone, file : String) -> String {
  @fs.read_text("\{self.dir}/\{file}")
}

///|
/// Writes a file as a person, or a channel's collector, would.
async fn Clone::put(self : Clone, file : String, text : String) -> Unit {
  let path = "\{self.dir}/\{file}"
  let (parent, _) = path.rev_split_once("/").unwrap()
  @fs.mkdir(parent.to_owned(), recursive=true, allow_existing=true)
  @fs.write_text(path, text, create_mode=CreateOrTruncate)
}

///|
/// Every file of the clone that git does not ignore, with what it holds.
async fn Clone::files(self : Clone) -> Map[String, String] {
  let listed = self.git(["ls-files", "-co", "--exclude-standard"])
  let files = Map([])
  for file in listed.split("\n") {
    if file != "" && @fs.exists("\{self.dir}/\{file}") {
      files[file.to_owned()] = self.read(file.to_owned())
    }
  }
  files
}

///|
/// A member's clone of the bare repository `hub`, made beside it.
async fn join(exe : String, hub : String, name : String) -> Clone {
  let (parent, _) = hub.rev_split_once("/").unwrap()
  let here : Clone = { exe, dir: parent.to_owned(), env: apart, }
  here.git(["clone", "-q", hub, name]) |> ignore
  let clone : Clone = { exe, dir: "\{parent}/\{name}", env: apart, }
  clone.git(["config", "user.name", name]) |> ignore
  clone.git(["config", "user.email", "\{name}@example.com"]) |> ignore
  clone
}

///|
/// Removes `dir` and everything under it, falling back to `rd /s /q` on Windows
/// where git marks object files read-only and `@fs.remove` cannot unlink them.
async fn remove_tree(dir : String) -> Unit nocancel {
  @fs.remove(dir, recursive=true) catch {
    _ =>
      @async.protect_from_cancel(() => {
        @process.run(
          "cmd",
          ["/c", "rd", "/s", "/q", dir],
          stdin=Empty,
          stdout=Collect,
          stderr=Collect,
          accepted_exit_code=_ => true,
        )
        |> ignore
      }) catch {
        _ => ()
      }
  }
}

///|
/// Two members' clones of one ledger, both synced, with one person in it and
/// a chat felix collects.
async fn team(body : async (Clone, Clone) -> Unit) -> Unit {
  let exe = binary()
  let dir = @fs.realpath(@fs.tmpdir(prefix="kith-and-kin"))
  defer remove_tree(dir)
  let here : Clone = { exe, dir, env: apart, }
  here.git(["init", "-q", "--bare", "-b", "main", "hub"]) |> ignore
  let felix = join(exe, "\{dir}/hub", "felix")
  felix.ok(["init"]) |> ignore
  felix.ok(["member", "felix", "--name", "Felix"]) |> ignore
  felix.ok(["person", "li-na", "--name", "李娜", "--wechat", "wxid_lina"])
  |> ignore
  felix.ok(["collect", "wechat", "wxid_lina", "--from", "2026-12-01"]) |> ignore
  felix.put(raw_file, raw)
  felix.ok(["sync"]) |> ignore
  let lin = join(exe, "\{dir}/hub", "lin")
  lin.ok(["member", "lin", "--name", "Lin"]) |> ignore
  lin.ok(["sync"]) |> ignore
  felix.ok(["sync"]) |> ignore
  body(felix, lin)
}

///|
let raw_file : String = "raw/wechat/felix/wxid_lina/2026-12.jsonl"

///|
let raw : String =
  #|{"seq":1,"line":"message","id":"81","at":"2026-12-05T02:00:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"text","text":"下周见，报价单带上"}
  #|{"seq":2,"line":"message","id":"82","at":"2026-12-05T02:01:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"voice","text":""}
  #|{"seq":3,"line":"transcript","of":"82","text":"周三下午三点","by":"whisper"}
  #|{"seq":4,"line":"message","id":"80","at":"2026-12-04T09:00:00Z","sender":{"id":"wxid_felix","name":"Felix"},"kind":"text","text":"late"}
  #|{"seq":5,"line":"recalled","of":"80"}
  #|

///|
/// One command of each kind that writes a record, in the order a ledger needs
/// them.
let every_write : Array[Array[String]] = [
  ["member", "felix", "--name", "Felix"],
  ["company", "acme", "--name", "Acme"],
  [
    "person", "li-na", "--name", "李娜", "--wechat", "wxid_lina", "--company",
    "acme",
  ],
  [
    "deal", "acme-2027", "--name", "年度合同", "--company", "acme", "--person",
    "li-na",
  ],
  ["collect", "wechat", "wxid_lina", "--from", "2026-12-01"],
  [
    "talk", "li-na", "--date", "2026-12-05", "--text", "约了下周三\n\nsource: 她说的",
    "--quote", "报价单带上", "--quote", "周三下午三点", "--source", "wechat:felix/wxid_lina/81",
    "--source", "wechat:felix/wxid_lina/82",
  ],
  ["fact", "acme", "--date", "2026-12-05", "--text", "一月批预算"],
  [
    "promise", "felix", "li-na", "--due", "2026-12-09", "--date", "2026-12-05", "--text",
    "带报价单",
  ],
  ["stage", "acme-2027", "lead", "--date", "2026-12-05"],
  ["reviewed", "wechat:felix/wxid_lina", "5", "--date", "2026-12-05"],
]

///|
async test "from init, the commands alone build a ledger of every kind" {
  let exe = binary()
  let dir = @fs.realpath(@fs.tmpdir(prefix="kith-and-kin"))
  defer remove_tree(dir)
  let here : Clone = { exe, dir, env: apart, }
  let made = here.ok(["init", "--stage", "lead", "--stage", "won"])
  assert_true(
    made
    is { "changed": true, "made": [".git", "ledger.kith"], "undo": Null, .. },
  )
  assert_true(here.ok(["init"]) is { "changed": false, "made": [], .. })
  assert_eq(here.refused(["init", "--stage", "lost"]).code, LedgerThere)
  here.git(["config", "user.email", "felix@example.com"]) |> ignore
  here.put(raw_file, raw)
  // Each write once to see, once to do, once again.
  async fn write(args : Array[String]) {
    let before = here.files()
    let seen = here.ok([..args, "--dry-run"])
    assert_eq(here.files(), before, msg="\{args.join(" ")} --dry-run")
    assert_eq(here.ok(args), seen)
    assert_true(
      seen is { "changed": true, "files": [String(file)], "undo": [_], .. } &&
      here.files().get(file) != before.get(file),
      msg=seen.stringify(),
    )
    let after = here.files()
    let again = here.ok(args)
    assert_true(
      again is { "changed": false, "files": [], "undo"? : None, .. },
      msg=again.stringify(),
    )
    assert_eq(here.files(), after)
    seen
  }

  let mut promise = ""
  for args in every_write {
    let answer = write(args)
    if args[0] == "promise" && answer is { "record": String(record), .. } {
      promise = record.split(" ").to_array()[2].to_owned()
    }
    if args[0] == "collect" {
      assert_true(answer is { "readers": String(_), .. })
    }
  }
  // It was due on the 9th, so on the 10th it is overdue; then it is kept.
  let overdue = ["promises", "--overdue", "--date"]
  assert_true(here.ok([..overdue, "2026-12-09"]) is { "promises": [], .. })
  assert_true(here.ok([..overdue, "2026-12-10"]) is { "promises": [_], .. })
  write(["done", promise, "--date", "2026-12-08"]) |> ignore
  assert_true(here.ok([..overdue, "2026-12-10"]) is { "promises": [], .. })
  assert_eq(
    here.refused(["drop", promise, "--date", "2026-12-08"]).code,
    NotOpen,
  )
  let second = here.ok(["promise", "li-na", "felix", "--text", "回电话"])
  guard second is { "record": String(record), .. } else { fail("no record") }
  write(["drop", record.split(" ").to_array()[2].to_owned()]) |> ignore
  let checked = here.ok(["check"])
  assert_eq(checked, { "checked": { "records": 14, "messages": 3 } })
  assert_true(here.ok(["fmt"]) is { "changed": false, "undo"? : None, .. })
}

///|
async test "a write's undo puts the file back, and loses nothing written since" {
  team((felix, _) => {
    // The line as it is answered, run by a shell that finds the binary.
    let bin = "\{felix.dir}/../bin"
    @fs.mkdir(bin)
    felix.spawn("ln", ["-s", felix.exe, "\{bin}/\{@core.binary}"]) |> ignore
    async fn undo(answer : Json) {
      guard answer is { "undo": [String(line)], .. } else {
        fail("no undo: \{answer.stringify()}")
      }
      let (code, out) = felix.spawn("sh", [
        "-c",
        "PATH=\"\{bin}:$PATH\"; \{line}",
      ])
      (code, @json.parse(out))
    }

    let before = felix.files()
    let edit = felix.ok(["person", "li-na", "--name", "Li Na"])
    let after = felix.files()
    let (_, undone) = undo(edit)
    assert_true(undone is { "changed": true, .. })
    assert_eq(felix.files(), before)
    assert_true(undo(edit).1 is { "changed": false, .. })
    undo(undone) |> ignore
    assert_eq(felix.files(), after)
    let fact = ["fact", "li-na", "--text"]
    let first = felix.ok([..fact, "one"])
    let second = felix.ok([..fact, "two"])
    let (code, refused) = undo(first)
    assert_eq(code, 1)
    assert_true(refused is { "faults": [{ "code": "changed_since", .. }], .. })
    undo(second) |> ignore
    undo(first) |> ignore
    assert_eq(felix.files(), after)
  })
}

///|
async test "writes at the same time lose none" {
  team((felix, _) => {
    @async.with_task_group(group => {
      for n in 0..<8 {
        group.spawn_bg(() => {
          felix.ok(["fact", "li-na", "--text", "fact \{n}"]) |> ignore
        })
      }
    })
    let found = felix.ok(["search", "fact "])
    assert_true(found is { "total": 8, .. }, msg=found.stringify())
  })
}

///|
async test "fmt lays out a file edited by hand, its comments kept" {
  team((felix, _) => {
    let file = "people/li-na.kith"
    let laid = "; met in Suzhou\nperson li-na\n  name    李娜\n  wechat  wxid_lina\n"
    felix.put(
      file, "; met in Suzhou\nperson   li-na\n name 李娜\n\twechat wxid_lina\n\n\n",
    )
    let fault = felix.refused(["check"])
    assert_eq((fault.code, fault.at.map(at => at.file)), (Layout, Some(file)))
    assert_true(felix.ok(["fmt"]) is { "files": [_], "undo": [_], .. })
    assert_eq(felix.read(file), laid)
    felix.ok(["check"]) |> ignore
  })
}

///|
async test "a person's phone and email are written, kept, cleared and shown" {
  team((felix, _) => {
    let file = "people/zhou-di.kith"
    felix.ok([
      "person", "zhou-di", "--name", "周迪", "--phone", "13757191239", "--phone",
      "+86-571-8888", "--email", "zhou@example.com",
    ])
    |> ignore
    assert_eq(
      felix.read(file),
      "person zhou-di\n  name   周迪\n  phone  13757191239\n  phone  +86-571-8888\n  email  zhou@example.com\n",
    )
    felix.ok(["fmt"]) |> ignore
    felix.ok(["check"]) |> ignore
    let shown = felix.ok(["show", "zhou-di"])
    assert_true(
      shown
      is {
        "fields": [
          { "field": "name", "value": "周迪", .. },
          { "field": "phone", "value": "13757191239", .. },
          { "field": "phone", "value": "+86-571-8888", .. },
          { "field": "email", "value": "zhou@example.com", .. },
        ],
        ..
      },
      msg=shown.stringify(),
    )
    felix.ok(["person", "zhou-di", "--wechat", "wxid_zhoudi"]) |> ignore
    assert_true(felix.read(file).contains("  phone   13757191239\n"))
    felix.ok(["person", "zhou-di", "--phone", ""]) |> ignore
    assert_eq(
      felix.read(file),
      "person zhou-di\n  name    周迪\n  email   zhou@example.com\n  wechat  wxid_zhoudi\n",
    )
    assert_eq(
      felix.refused(["person", "zhou-di", "--phone", "call me"]).code,
      Syntax,
    )
  })
}

///|
async test "two members write in the same month and both sync" {
  team((felix, lin) => {
    felix.ok(["talk", "li-na", "--text", "felix's"]) |> ignore
    lin.ok(["talk", "li-na", "--text", "lin's"]) |> ignore
    let dry = felix.ok(["sync", "--dry-run"])
    assert_eq(felix.git(["rev-list", "--count", "@{u}..HEAD"]), "0")
    let sent = felix.ok(["sync"])
    assert_eq(sent, dry)
    assert_true(
      sent
      is { "changed": true, "committed": [_], "pulled": 0, "pushed": 1, .. },
    )
    assert_true(lin.ok(["sync"]) is { "pulled": 1, "pushed": 1, .. })
    // It only takes in lin's: nothing to send.
    assert_true(felix.ok(["sync"]) is { "changed": false, "pulled": 1, .. })
    assert_eq(felix.files(), lin.files())
    assert_true(felix.ok(["search", "'s"]) is { "total": 2, .. })
  })
}

///|
/// Runs lin's sync, which must be refused, and holds it to what a stop leaves:
/// nothing pushed, lin's work in a commit, the files as they were.
async fn stopped(lin : Clone) -> @core.Fault {
  let files = lin.files()
  let hub = lin.git(["ls-remote", "origin", "refs/heads/main"])
  let before = lin.git(["rev-parse", "HEAD"])
  let fault = lin.refused(["sync"])
  assert_eq(lin.git(["ls-remote", "origin", "refs/heads/main"]), hub)
  assert_eq(lin.files(), files)
  assert_eq(lin.git(["status", "--porcelain"]), "")
  assert_eq(lin.git(["symbolic-ref", "--short", "HEAD"]), "main")
  assert_eq(lin.git(["rev-parse", "HEAD~1"]), before)
  fault
}

///|
async test "a conflict in one profile stops the second member's sync" {
  team((felix, lin) => {
    felix.ok(["person", "li-na", "--name", "Li Na"]) |> ignore
    lin.ok(["person", "li-na", "--name", "Lina"]) |> ignore
    felix.ok(["sync"]) |> ignore
    let fault = stopped(lin)
    assert_eq(fault.code, Conflict)
    assert_true(fault.message.contains("people/li-na.kith"), msg=fault.message)
    // The fix it gives, done.
    lin.spawn("git", ["pull", "-q", "--rebase"]) |> ignore
    lin.git(["checkout", "--theirs", "people/li-na.kith"]) |> ignore
    assert_eq(lin.refused(["sync"]).code, Unsaved)
    lin.git(["add", "people/li-na.kith"]) |> ignore
    lin.git(["-c", "core.editor=true", "rebase", "--continue"]) |> ignore
    assert_true(lin.ok(["sync"]) is { "committed": [], "pushed": 1, .. })
  })
}

///|
/// Commits and pushes what felix's clone holds, around the tool.
async fn around(felix : Clone) -> String {
  felix.git(["add", "-A"]) |> ignore
  felix.git(["commit", "-q", "-m", "by hand"]) |> ignore
  let commit = felix.git(["rev-parse", "HEAD"])
  felix.git(["commit", "-q", "--allow-empty", "-m", "a later one"]) |> ignore
  felix.git(["push", "-q"]) |> ignore
  commit
}

///|
async test "a bad commit pushed around the tool stops a sync, and is named" {
  team((felix, lin) => {
    let file = "journal/2026/12/felix.kith"
    felix.put(
      file, "2026-12-05 talk li-na by felix\n  约了\n  > 报价单戴上\n  source wechat:felix/wxid_lina/81\n",
    )
    let commit = around(felix)
    lin.ok(["fact", "li-na", "--text", "lin's"]) |> ignore
    let fault = stopped(lin)
    assert_eq(fault.code, NotVerbatim)
    guard fault.at is Some(at) else { fail("no place") }
    assert_eq((at.file, at.line, at.commit), (file, 3, Some(commit)))
    assert_true(
      fault.fix.contains("or take the commit back, `git revert \{commit}`;"),
      msg=fault.fix,
    )
    // The fix it gives, done.
    lin.git(["pull", "-q", "--rebase"]) |> ignore
    lin.git(["revert", "--no-edit", commit]) |> ignore
    lin.ok(["sync"]) |> ignore
  })
}

///|
async test "a raw line edited after it was pushed is a fault, here and pulled" {
  team((felix, lin) => {
    felix.put(
      raw_file,
      raw.replace(old="报价单带上", new="报价单别带"),
    )
    let fault = felix.refused(["check"])
    guard fault.at is Some(at) else { fail("no place") }
    assert_eq((fault.code, at.file, at.line), (RawChanged, raw_file, 1))
    assert_eq(felix.refused(["sync"]).code, RawChanged)
    let commit = around(felix)
    lin.ok(["fact", "li-na", "--text", "lin's"]) |> ignore
    let fault = stopped(lin)
    assert_eq(fault.code, RawChanged)
    assert_eq(fault.at.bind(at => at.commit), Some(commit))
    assert_true(
      fault.fix.contains(
        "`git pull --rebase --autostash && git revert \{commit} && git push`",
      ),
      msg=fault.fix,
    )
    // The fix it gives, done: only a push around the tool takes it back.
    lin.git(["pull", "-q", "--rebase"]) |> ignore
    lin.git(["revert", "--no-edit", commit]) |> ignore
    assert_eq(lin.refused(["sync"]).code, RawChanged)
    lin.git(["push", "-q"]) |> ignore
    lin.ok(["sync"]) |> ignore
    assert_eq(lin.read(raw_file), raw)
  })
}

///|
async test "sync commits the ledger's files alone, and no file too large" {
  team((felix, _) => {
    felix.put("ledger.kith", felix.read("ledger.kith") + "  git-limit  1 MiB\n")
    felix.ok(["fmt"]) |> ignore
    let media = (name : String) => "media/\{name[:2]}/\{name}"
    let small = media("a".repeat(64))
    let large = media("b".repeat(64))
    felix.put(small, "small")
    felix.put(large, "x".repeat(1024 * 1024 + 1))
    // Staged or not, it stays out.
    felix.git(["add", large]) |> ignore
    let sent = felix.ok(["sync"])
    guard sent is { "committed": committed, "left": left, .. } else {
      fail(sent.stringify())
    }
    assert_eq(committed, ["ledger.kith", small])
    assert_eq(left, [{ "file": large, "size": 1048577 }])
    assert_false(felix.git(["ls-tree", "-r", "HEAD"]).contains(large))
  })
}

///|
/// Beside lin's ledger, files that are none of its: one changed, one staged and
/// then changed again, one staged new and one git does not track; and a record
/// of lin's to send, when felix sent a file and a record before.
async fn beside(
  felix : Clone,
  lin : Clone,
) -> (String, Map[String, String], String) {
  for name in ["notes.md", "skills/reply.md", "theirs.md"] {
    felix.put(name, "one\n")
  }
  around(felix) |> ignore
  lin.ok(["sync"]) |> ignore
  felix.put("theirs.md", "two\n")
  around(felix) |> ignore
  felix.ok(["fact", "li-na", "--text", "felix's"]) |> ignore
  felix.ok(["person", "li-na", "--name", "Li Na"]) |> ignore
  felix.ok(["sync"]) |> ignore
  lin.put("notes.md", "changed\n")
  lin.put("skills/reply.md", "staged\n")
  lin.put("new.md", "staged new\n")
  lin.git(["add", "skills/reply.md", "new.md"]) |> ignore
  lin.put("skills/reply.md", "staged, then changed\n")
  lin.put("draft.md", "untracked\n")
  let (state, files) = lin.others()
  assert_eq(
    state,
    (
      #|A  new.md
      #| M notes.md
      #|MM skills/reply.md
      #|?? draft.md
    ),
  )
  lin.ok(["fact", "li-na", "--text", "lin's"]) |> ignore
  (state, files, lin.git(["diff", "--cached"]))
}

///|
/// What git says of the files that are none of the ledger's, and what each
/// changed one holds.
async fn Clone::others(self : Clone) -> (String, Map[String, String]) {
  let (_, out) = self.spawn("git", ["status", "--porcelain", "-uall"])
  let lines = [
    for line in out.split("\n") if line != "" && !line.has_suffix(".kith") => {
      line.to_owned()
    }
  ]
  let files = Map([])
  for line in lines {
    let path = line[3:].to_owned()
    files[path] = self.read(path)
  }
  (lines.join("\n"), files)
}

///|
async test "sync sends the ledger's files alone, and leaves the others as they were" {
  team((felix, lin) => {
    let (state, files, staged) = beside(felix, lin)
    let sent = lin.ok(["sync"])
    assert_true(
      sent is { "committed": [_], "pulled": 3, "pushed": 1, .. },
      msg=sent.stringify(),
    )
    assert_eq(lin.others(), (state, files))
    assert_eq(lin.git(["diff", "--cached"]), staged)
    assert_eq(
      lin.git(["diff", "--name-only", "HEAD~1", "@{u}"]),
      "journal/\{lin.git(["log", "-1", "--format=%cd", "--date=format-local:%Y/%m"])}/lin.kith",
    )
    assert_eq(lin.read("theirs.md"), "two\n")
    assert_true(lin.ok(["search", "'s"]) is { "total": 2, .. })
    // One both changed stops the pull whole; the fix it gives, done.
    felix.ok(["sync"]) |> ignore
    felix.put("notes.md", "felix's\n")
    around(felix) |> ignore
    lin.ok(["fact", "li-na", "--text", "more"]) |> ignore
    let fault = lin.refused(["sync"])
    assert_eq(fault.code, Unsaved)
    assert_true(fault.message.contains("notes.md"), msg=fault.message)
    assert_eq(lin.others(), (state, files))
    lin.put("notes.md", "one\n")
    assert_true(lin.ok(["sync"]) is { "committed": [], "pushed": 1, .. })
    assert_eq(lin.read("notes.md"), "felix's\n")
  })
}

///|
async test "a sync killed anywhere in its pull leaves the others as they were" {
  team((felix, lin) => {
    let (state, files, staged) = beside(felix, lin)
    let (_, git) = lin.spawn("which", ["git"])
    let bin = "\{lin.dir}/../bin"
    @fs.mkdir(bin)
    // git, which kills the sync that runs it before the command $KILL begins;
    // `half` stands for a checkout that was killed with it.
    @fs.write_text(
      "\{bin}/git",
      (
        $|#!/bin/sh
        $|case " $* " in *" ${KILL#half } "*)
        $|  [ "$KILL" = "${KILL#half }" ] || { \{git.trim()} show "$6:theirs.md" >theirs.md; rm people/li-na.kith;
        $|    ! \{git.trim()} cat-file -e "$6:companies/acme.kith" 2>/dev/null ||
        $|    { mkdir -p companies; \{git.trim()} show "$6:companies/acme.kith" >companies/acme.kith; }; }
        $|  kill -9 $PPID; exit 1 ;;
        $|esac
        $|exec \{git.trim()} "$@"
        $|
      ),
      create_mode=CreateOrTruncate,
    )
    @fs.chmod("\{bin}/git", 0o755)
    let path = "\{bin}:\{@env.get_env_var("PATH").unwrap()}"
    for
      kill in [
        "fetch", "worktree", "reset", "rebase", "checkout", "half checkout", "push",
      ] {
      let env = lin.env.copy()
      env["PATH"] = path
      env["KILL"] = kill
      let (_, out) = { ..lin, env, }.spawn(lin.exe, ["sync"])
      assert_eq(out, "", msg="\{kill}: \{out}")
      if kill != "half checkout" {
        assert_eq(lin.others(), (state, files), msg=kill)
      }
      assert_eq(lin.git(["diff", "--cached"]), staged, msg=kill)
    }
    assert_true(lin.ok(["sync"]) is { "pushed": 1, .. })
    assert_eq(lin.others(), (state, files))
    assert_eq(lin.git(["diff", "--cached"]), staged)
    assert_eq(lin.read("theirs.md"), "two\n")
    assert_true(lin.ok(["search", "'s"]) is { "total": 2, .. })
    assert_true(lin.read("people/li-na.kith").contains("Li Na"))
    assert_eq(lin.git(["for-each-ref", "refs/kith-and-kin"]), "")
    assert_false(lin.git(["worktree", "list"]).contains("\n"))
    // A file the pull adds, written by a checkout killed midway, is the pull's
    // and not the member's to commit.
    felix.ok(["company", "acme", "--name", "Acme"]) |> ignore
    felix.ok(["person", "li-na", "--name", "Lina"]) |> ignore
    felix.ok(["sync"]) |> ignore
    let env = lin.env.copy()
    env["PATH"] = path
    env["KILL"] = "half checkout"
    { ..lin, env, }.spawn(lin.exe, ["sync"]) |> ignore
    let sent = lin.ok(["sync"])
    assert_true(sent is { "committed": [], .. }, msg=sent.stringify())
    assert_true(lin.read("companies/acme.kith").contains("Acme"))
    assert_true(lin.read("people/li-na.kith").contains("Lina"))
    assert_eq(lin.others(), (state, files))
  })
}

///|
async test "a rebase that fails with no conflict is named as git's failure" {
  team((felix, lin) => {
    felix.ok(["fact", "li-na", "--text", "felix's"]) |> ignore
    felix.ok(["sync"]) |> ignore
    lin.ok(["fact", "li-na", "--text", "lin's"]) |> ignore
    let (_, git) = lin.spawn("which", ["git"])
    let bin = "\{lin.dir}/../bin"
    @fs.mkdir(bin)
    @fs.write_text(
      "\{bin}/git",
      (
        $|#!/bin/sh
        $|case " $* " in *" rebase "*) echo "fatal: no rebase here" >&2; exit 1 ;; esac
        $|exec \{git.trim()} "$@"
        $|
      ),
      create_mode=CreateOrTruncate,
    )
    @fs.chmod("\{bin}/git", 0o755)
    let env = lin.env.copy()
    env["PATH"] = "\{bin}:\{@env.get_env_var("PATH").unwrap()}"
    let fault = { ..lin, env, }.refused(["sync"])
    assert_eq(fault.code, GitFailed)
    assert_true(fault.message.contains("no rebase here"), msg=fault.message)
    assert_true(lin.ok(["sync"]) is { "pulled": 1, "pushed": 1, .. })
  })
}

///|
async test "sync with no upstream says how to set one" {
  let exe = binary()
  let dir = @fs.realpath(@fs.tmpdir(prefix="kith-and-kin"))
  defer remove_tree(dir)
  let here : Clone = { exe, dir, env: apart, }
  here.ok(["init"]) |> ignore
  assert_eq(here.refused(["sync"]).code, NoUpstream)
}

///|
async test "the queries answer from a late message, a transcript and a recall" {
  team((felix, _) => {
    let shown = felix.ok(["show", "li-na"])
    assert_true(
      shown
      is {
        "last_contact": "2026-12-05",
        "chats": [
          { "chat": "wechat:felix/wxid_lina", "seq": 5, "reviewed": 0, .. },
        ],
        ..
      },
      msg=shown.stringify(),
    )
    let quiet = day => felix.ok(["quiet", "--days", "7", "--date", day])
    assert_true(quiet("2026-12-11") is { "quiet": [], .. })
    assert_true(
      quiet("2026-12-12")
      is { "quiet": [{ "person": "li-na", "days": 7, .. }], .. },
    )
    let heard = felix.ok(["search", "三点"])
    assert_true(
      heard
      is {
        "messages": [
          { "source": "wechat:felix/wxid_lina/82", "recalled": false, .. },
        ],
        ..
      },
    )
    assert_true(
      felix.ok(["search", "LATE"])
      is { "messages": [{ "seq": 4, "recalled": true, .. }], .. },
    )
    assert_eq(felix.refused(["show", "nobody"]).code, Unknown)
    for
      args in [
        ["quiet", "--days", "0"],
        ["quiet", "--days", "week"],
        ["pending", "--chat", "wxid_lina"],
      ] {
      let fault = felix.refused(args)
      assert_eq(fault.code, Usage)
      assert_true(
        fault.message.contains("`\{args[1]}` takes"),
        msg=fault.message,
      )
    }
  })
}

///|
async test "the ledger is --dir's, or the nearest upward; doctor says which" {
  wechat(world => {
    let felix = world.felix
    let up : Clone = { ..felix, dir: "\{felix.dir}/people", }
    let whole : Json = {
      "ledger": felix.dir,
      "member": "felix",
      "wxread_keys": null,
      "findings": [],
    }
    assert_eq(up.ok(["doctor"]), whole)
    let out : Clone = { ..felix, dir: "\{felix.dir}/..", }
    assert_eq(out.ok(["doctor", "--dir", felix.dir]), whole)
    assert_true(
      out.ok(["doctor"])
      is { "ledger": Null, "member": Null, "findings": [_], .. },
    )
    assert_eq(out.refused(["check"]).code, NoLedger)
    felix.git(["config", "user.email", "nobody@example.com"]) |> ignore
    assert_true(
      felix.ok(["doctor"])
      is { "ledger": String(_), "member": Null, "findings": [_], .. },
    )
    assert_eq(felix.refused(["fact", "li-na", "--text", "x"]).code, NoMember)
  })
}

///|
/// The text of the first block of `topic` fenced as `lang`.
fn example(topic : String, lang : String) -> String raise {
  let text = manual().topic_help(topic)
  guard text.split_once("```\{lang}\n") is Some((_, rest)) &&
    rest.split_once("```") is Some((block, _)) else {
    fail("no \{lang} block in \{topic}")
  }
  block.to_owned()
}

///|
test "the manual's examples are what the tool reads and writes" {
  let text = example(@core.format_topic, "kith")
  let file = @kith.File::parse(text)
  assert_true(file.flaws.is_empty())
  assert_eq(@kith.print(file.blocks), text)
  let raw = example("raw", "jsonl")
  let files = [
    ("ledger.kith", "ledger\n  stage  lead\n"),
    (
      "members/felix.kith", "member felix\n  name   Felix\n  email  felix@example.com\n\ncollect wechat wxid_abc123 by felix from 2026-12-01\n",
    ),
    ("raw/wechat/felix/wxid_abc123/2026-12.jsonl", raw),
  ]
  let ledger = @ledger.Ledger::read(files)
  assert_true(ledger.faults().is_empty())
  assert_eq(ledger.counts(), (3, 2))
}

///|
async test "a pulled file that is no text stops a sync as a fault does" {
  team((felix, lin) => {
    let file = "people/wu.kith"
    felix.spawn("sh", ["-c", "printf 'person wu\\n  name  \\377\\n' > \{file}"])
    |> ignore
    around(felix) |> ignore
    lin.ok(["fact", "li-na", "--text", "lin's"]) |> ignore
    assert_true(stopped(lin).message.contains(file))
  })
}
