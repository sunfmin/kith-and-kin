///|
/// The binary built for native: the path of its executable.
async fn binary() -> String {
  let built = @process.run(
    "moon",
    ["build", "--target", "native", "cmd/main"],
    stdout=Collect,
    stderr=Collect,
  )
  let path = built
    .stdout_text()
    .split("\n")
    .filter_map(line => {
      let line = line.trim()
      if line.has_suffix("main.exe") {
        line.split(" ").to_array().last().map(path => path.to_owned())
      } else {
        None
      }
    })
  guard path.next() is Some(path) else {
    fail("`moon build` named no main.exe: \{built.stdout_text()}")
  }
  path
}

///|
/// What the real binary answers `args`: its exit code, stdout and stderr.
/// `exe` is the binary already built, when a test has it.
async fn run(args : Array[String], exe? : String) -> (Int32, String, String) {
  let exe = match exe {
    Some(exe) => exe
    None => binary()
  }
  let ran = @process.run(
    exe,
    args,
    stdin=Empty,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  (ran.exit_code, ran.stdout_text(), ran.stderr_text())
}

///|
async test "--version names the binary and its stamped version" {
  let (code, out, err) = run(["--version"])
  assert_eq((code, err), (0, ""))
  assert_true(out.has_prefix("\{@core.binary} 0.1.0"), msg=out)
}

///|
async test "--help answers the manual's index" {
  let (code, out, err) = run(["--help"])
  assert_eq((code, err), (0, ""))
  assert_eq(out, manual().index())
}

///|
async test "a command there is not is refused: usage, exit 2" {
  let (code, out, err) = run(["nosuch"])
  assert_eq((code, err), (2, ""))
  let answer : @core.Answer = @json.from_json(@json.parse(out))
  guard answer is Refused(faults~, ..) && faults.length() == 1 else {
    fail("not one fault: \{out}")
  }
  assert_eq(faults[0].code, Usage)
  assert_eq(
    faults[0].fix,
    "run `\{@core.binary} --help`, then the command with what it takes",
  )
}

///|
async test "--json, before the command or after, changes no answer: each is JSON without it" {
  let exe = binary()
  let args = ["check", "--dir", "/no/such/ledger"]
  let plain = run(args, exe~)
  @json.parse(plain.1) |> ignore
  assert_eq(run(["--json", ..args], exe~), plain)
  assert_eq(run([..args, "--json"], exe~), plain)
}

///|
test "the manual is whole" {
  @help.check(manual())
}

///|
test "a command's --help is its own page, and help all is the whole manual" {
  let help = manual()
  let title = "`\{@core.binary} init`"
  guard help.parse(["init", "--help"]) is Answer(page) else {
    fail("init --help answered no page")
  }
  assert_true(page.has_prefix("# \{title}\n"), msg=page)
  assert_false(page.contains("`\{@core.binary} sync`"), msg=page)
  let whole = help.topic_help("all")
  assert_true(whole.contains(title) && whole.contains("`\{@core.binary} sync`"))
  assert_true(whole.length() > page.length())
  // A name that is no command is refused, naming those that are.
  try help.command_help("nosuch") catch {
    @help.Faults(faults) => {
      assert_eq(faults.length(), 1)
      assert_true(faults[0].has_prefix("no command `nosuch`; commands are "))
      assert_true(faults[0].contains("init"), msg=faults[0])
    }
  } noraise {
    _ => fail("a command there is not answered a page")
  }
}

///|
test "a topic's `#` heading, and one past `######`, are the manual's faults" {
  let topic = @help.Topic::new(
    "bad",
    (
      #|A topic with headings the manual cannot place.
      #|
      #|# Title
      #|
      #|#### Deep enough
      #|
      #|##### Too deep
      #|
      #|```
      #|# A comment in a fence
      #|```
    ),
  )
  let faults = try {
    @help.check(manual().topic(topic))
    []
  } catch {
    @help.Faults(faults) => faults
  }
  let at = "topic `bad`"
  assert_true(
    faults.contains(
      "\{at}: a `#` heading; the manual writes the title, start sections at `##`",
    ),
    msg=faults.join("\n"),
  )
  assert_true(
    faults.contains(
      "\{at}: the heading `##### Too deep` would sit past `######` in the manual",
    ),
    msg=faults.join("\n"),
  )
  assert_eq(faults.filter(fault => fault.has_prefix(at)).length(), 2)
}
