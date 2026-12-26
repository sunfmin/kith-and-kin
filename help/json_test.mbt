///|
/// The commands of a small manual, for the tests of the shared flag
/// `--json`: one that answers words, a stream, one declared `json`, and one
/// that declares a `--json` of its own.
priv enum Probe {
  Plain
  Follow
  Export
  Own
}

///|
impl @help.Command for Probe with fn help(self) {
  let group = "Run by the agent"
  match self {
    Plain => @help.CommandHelp::new("plain", group~, text="Answers words.")
    Follow =>
      @help.CommandHelp::new("follow", group~, text="Follows.", stream=true)
    Export =>
      @help.CommandHelp::new("export", group~, text="Exports.", json=true)
    Own =>
      @help.CommandHelp::new("own", group~, text="Its own flag.", args=[
        @help.Arg::flag("json", help="Declared by hand."),
      ])
  }
}

///|
test "a command answers JSON when --json is given or it always does, whatever the others do" {
  let help : @help.Help[Probe] = @help.Help::new("kk", text="A probe.", commands=[
    Plain,
    Follow,
    Export,
  ])
  assert_false(help.json(["plain"]))
  assert_true(help.json(["plain", "--json"]))
  assert_true(help.json(["--json", "plain"]))
  assert_true(help.json(["follow"]))
  assert_true(help.json(["export"]))
  // A refused argv is read the same, but for what follows `--`.
  assert_true(help.json(["plain", "--nosuch", "--json"]))
  assert_false(help.json(["plain", "--nosuch", "--", "--json"]))
}

///|
test "--json declared by hand is refused, by the tool or by one command alone" {
  let flag = @help.Arg::flag("json", help="Declared by hand.")
  let by_tool : @help.Help[Probe] = @help.Help::new(
    "kk",
    text="A probe.",
    args=[flag],
    commands=[Plain],
  )
  let by_command : @help.Help[Probe] = @help.Help::new("kk", text="A probe.", commands=[
    Plain,
    Own,
  ])
  for help in [by_tool, by_command] {
    try @help.check(help) catch {
      @help.Faults(faults) =>
        assert_true(
          faults.iter().any(f => f.contains("is declared by hand")),
          msg=faults.join("\n"),
        )
    } noraise {
      _ => fail("a --json declared by hand passed")
    }
  }
}

///|
test "the whole manual lists the shared arguments once, a command's own page lists them too" {
  let help : @help.Help[Probe] = @help.Help::new("kk", text="A probe.", commands=[
    Plain,
  ])
  let listed = "Answer the command's one JSON object"
  assert_eq(help.manual().split(listed).count(), 2)
  assert_eq(help.command_help("plain").split(listed).count(), 2)
}

///|
test "a blank line inside a text of several lines stays empty, not indented" {
  assert_eq(@help.words({ "a": "x\n\ny" }), "a:\n  x\n\n  y")
}
