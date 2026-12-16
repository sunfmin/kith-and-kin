///|
/// The commands of a small manual, for the tests of the generated
/// `Request` and its JSON.
priv enum Probe {
  Note
  Show
  Tag
}

///|
impl Command for Probe with fn help(self) {
  match self {
    Note =>
      CommandHelp::new("note", group="Run by the agent", text="Notes.", args=[
        Arg::positional("verb", help="What to do.", values=[
          ("add", "Adds one."),
          ("drop-all", "Drops them all."),
        ]),
        Arg::option("text", help="The text.", field=Text, verbs=["add"]),
      ])
    Show =>
      CommandHelp::new("show", group="Run by the agent", text="Shows.", args=[
        Arg::option("title", help="The title.", field=Optional(Text)),
        Arg::option("empty", help="Defaults to nothing.", default=""),
        Arg::option("mode", help="Defaults to brief.", default="brief"),
      ])
    Tag =>
      CommandHelp::new("tag", group="Run by the agent", text="Tags.", args=[
        Arg::positional("verb", help="What to do.", values=[
          ("set", "Sets one."),
        ]),
      ])
  }
}

///|
fn probe_manual() -> Help[Probe] {
  Help::new("kk", text="A probe.", commands=[Note, Show, Tag])
}

///|
test "an option's empty default is not shown, a nonempty one is" {
  let page = probe_manual().command_help("show")
  assert_true(page.contains("  - Default: `brief`\n"), msg=page)
  assert_false(page.contains("  - Default: ``"), msg=page)
}

///|
test "each verb enum holds its own command's verbs, in Pascal case" {
  let source = probe_manual().request_source(rewrite="kk generate")
  guard source.find("pub(all) enum NoteVerb {") is Some(start) else {
    fail(source)
  }
  let rest = source[start:].to_owned()
  guard rest.find("\n}\n") is Some(end) else { fail(source) }
  let note_verbs = rest[:end + 1].to_owned()
  assert_true(note_verbs.contains("  Add(text~ : String)\n"), msg=note_verbs)
  assert_true(note_verbs.contains("  DropAll\n"), msg=note_verbs)
  assert_false(note_verbs.contains("Set"), msg=note_verbs)
  assert_true(source.contains("pub(all) enum TagVerb {"), msg=source)
}

///|
/// A request of one field, `name`, read through [Fields].
#derive(Eq, Debug)
priv struct Named {
  name : String
}

///|
impl @json.FromJson for Named with fn from_json(json, path) {
  let fields = Fields::new(json, path)
  let _ = fields.command()
  let name : String = fields.need("name")
  fields.end()
  { name, }
}

///|
test "a request with a key it does not take is refused" {
  let good : Json = { "command": "x", "name": "a" }
  let named : Named = @json.from_json(good)
  assert_eq(named, { name: "a", })
  let extra : Json = { "command": "x", "name": "a", "stray": 1 }
  let refused = try {
    let _ : Named = @json.from_json(extra)
    None
  } catch {
    error => Some(error.to_string())
  }
  guard refused is Some(why) else { fail("a stray key was taken") }
  assert_true(why.contains("`stray`"), msg=why)
}

///|
test "an option given empty is no value of its field, one given is" {
  let help = probe_manual()
  for
    case in [
      (["show", "--title", ""], Json::null()),
      (["show", "--title", "hello"], Json::string("hello")),
    ] {
    let (argv, title) = case
    guard help.parse(argv) is Run(command, matches) else {
      fail("`\{argv.join(" ")}` is not run")
    }
    assert_eq(
      help.request(command, matches),
      Ok(tagged("show", [("title", title)])),
    )
  }
}

///|
test "a verb's field and a shared one may not share a key" {
  let help : Help[Probe] = {
    ..probe_manual(),
    commands: [
      (
        Note,
        CommandHelp::new("note", group="Run by the agent", text="Notes.", args=[
          Arg::positional("verb", help="What to do.", values=[
            ("add", "Adds one."),
          ]),
          Arg::option("text", help="The text.", field=Text),
          Arg::option("body", help="The body.", field=Text, key="text", verbs=[
            "add",
          ]),
        ]),
      ),
    ],
  }
  let faults = try {
    check(help)
    []
  } catch {
    Faults(faults) => faults
  }
  assert_true(
    faults.contains("`--body <body>` of `kk note`: a second field `text`"),
    msg=faults.join("\n"),
  )
}

///|
test "a command line that is no command's is refused, saying why" {
  let help = probe_manual()
  for
    case in [
      (["note", "bogus"], "`<verb>` takes "),
      (["show", "--nosuch"], "--nosuch"),
      ([], "run `kk --help`"),
    ] {
    let (argv, why) = case
    guard help.parse(argv) is Refused(said) else {
      fail("`\{argv.join(" ")}` is not refused")
    }
    assert_true(said.contains(why), msg=said)
    assert_false(said.has_prefix("error: "), msg=said)
  }
}
