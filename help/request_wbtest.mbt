///|
/// The commands of a small manual, for the tests of the generated
/// `Request` and its JSON.
priv enum Probe {
  Note
  Show
  Tag
  Find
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
    Find =>
      CommandHelp::new("find", group="Run by the agent", text="Finds.", args=[
        Arg::option("id", help="Which.", value_name="ID", field=Text),
        Arg::option("limit", help="How many.", field=Whole, default="20"),
        Arg::option("tag", help="Its tags.", repeatable=true, field=List(Text)),
        Arg::flag("whole", help="All of it.", field=Switch),
      ])
  }
}

///|
fn probe_manual() -> Help[Probe] {
  Help::new("kk", text="A probe.", commands=[Note, Show, Tag, Find])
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
test "a manual without verbs generates no verb enum: the request's is closed, then its JSON" {
  let help : Help[Probe] = Help::new("kk", text="A probe.", commands=[
    Show,
    Find,
  ])
  let source = help.request_source(rewrite="kk generate")
  guard source.find("pub(all) enum Request {\n") is Some(start) else {
    fail(source)
  }
  let rest = source[start:].to_owned()
  guard rest.find("\n}\n") is Some(end) else { fail(source) }
  let after = rest[end + 3:].to_owned()
  assert_true(after.has_prefix("\n///|\n/// The request as JSON: "), msg=after)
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
test "a field its argument cannot fill is refused, saying why" {
  let help : Help[Probe] = {
    ..probe_manual(),
    commands: [
      (
        Note,
        CommandHelp::new(
          "note",
          group="Run by the agent",
          text="Notes.",
          request=false,
          args=[Arg::option("text", help="The text.", field=Text)],
        ),
      ),
      (
        Find,
        CommandHelp::new("find", group="Run by the agent", text="Finds.", args=[
          Arg::flag("whole", help="All of it.", field=Text),
          Arg::option("tag", help="Its tags.", field=List(Text)),
          Arg::option("id", help="Which.", field=Text, key="verb"),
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
  for
    fault in [
      "`--text <text>` of `kk note` declares a field, and the command is no request",
      "`--whole` of `kk find`: a flag's field, and only a flag's, is `Switch`", "`--tag <tag>` of `kk find`: a `List` field is a repeatable option's",
      "`--id <id>` of `kk find`: its key `verb` is the request's tag",
    ] {
    assert_true(faults.contains(fault), msg=faults.join("\n"))
  }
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

///|
/// A request read as a generated `FromJson` reads it: `show`, its `limit`
/// defaulted and its `title` optional.
#derive(Eq, Debug)
priv struct Asked {
  limit : Int32
  title : String?
}

///|
impl @json.FromJson for Asked with fn from_json(json, path) {
  let fields = Fields::new(json, path)
  let asked : Asked = match (fields.command(), fields.verb()) {
    ("show", None) =>
      { limit: fields.or("limit", 20), title: fields.optional("title"), }
    (command, verb) => raise fields.unknown(command, verb)
  }
  fields.end()
  asked
}

///|
test "a field left out is its default or none, and one given is read" {
  let cases : Array[(Json, Asked)] = [
    ({ "command": "show" }, { limit: 20, title: None, }),
    ({ "command": "show", "title": null }, { limit: 20, title: None, }),
    (
      { "command": "show", "limit": 3, "title": "a" },
      { limit: 3, title: Some("a"), },
    ),
  ]
  for case in cases {
    let asked : Asked = @json.from_json(case.0)
    assert_eq(asked, case.1)
  }
}

///|
test "a command or a verb no request names is refused by its name" {
  let cases : Array[(Json, String)] = [
    ({ "command": "note" }, "no command `note`"),
    ({ "command": "note", "verb": "burn" }, "no command `note burn`"),
  ]
  for case in cases {
    let (json, why) = case
    let refused = try {
      let _ : Asked = @json.from_json(json)
      ""
    } catch {
      error => error.to_string()
    }
    assert_true(refused.contains(why), msg=refused)
  }
}

///|
test "each field of a request is read as its argument declares it" {
  let help = probe_manual()
  let request = argv => {
    guard help.parse(argv) is Run(command, matches) else {
      fail("`\{argv.join(" ")}` is not run")
    }
    help.request(command, matches)
  }
  assert_eq(
    request(["find", "--id", "a"]),
    Ok(
      tagged("find", [("id", "a"), ("limit", 20), ("tag", []), ("whole", false)]),
    ),
  )
  assert_eq(
    request([
      "find", "--id", "a", "--limit", "3", "--tag", "x", "--tag", "y", "--whole",
    ]),
    Ok(
      tagged("find", [
        ("id", "a"),
        ("limit", 3),
        ("tag", ["x", "y"]),
        ("whole", true),
      ]),
    ),
  )
  assert_eq(request(["find"]), Err("`kk find` takes `--id <ID>`"))
  assert_eq(
    request(["find", "--id", "a", "--limit", "few"]),
    Err("`--limit` is a whole number, not `few`"),
  )
}

///|
test "the generated source closes each block it opens, a command without verbs no more" {
  let source = probe_manual().request_source(rewrite="kk generate")
  let lines = source.split("\n").to_array()
  let opened = lines
    .filter(line => !line.has_prefix(" ") && line.has_suffix(" {"))
    .length()
  let closed = lines.filter(line => line == "}").length()
  assert_eq(closed, opened, msg=source)
}

///|
test "an optional field is written as its value or null, never as an array" {
  assert_eq(nullable(Some(4)), Json::number(4))
  assert_eq(nullable((None : Int32?)), Json::null())
}

///|
/// The small manual, with a fault in each of two topics.
fn faulty_manual() -> Help[Probe] {
  let heading = "Opens.\n\n# Title"
  probe_manual()
  .topic(Topic::new("one", heading))
  .topic(Topic::new("two", heading))
}

///|
test "a manual's faults are shown each on a line of its own" {
  let shown = try {
    check(faulty_manual())
    ""
  } catch {
    faults => "\{faults}"
  }
  assert_eq(
    shown,
    (
      #|topic `one`: a `#` heading; the manual writes the title, start sections at `##`
      #|topic `two`: a `#` heading; the manual writes the title, start sections at `##`
    ),
  )
}

///|
test "--help of a manual with faults is refused, naming every one" {
  guard faulty_manual().parse(["--help"]) is Refused(why) else {
    fail("a manual with faults answers its index")
  }
  assert_eq(
    why, "topic `one`: a `#` heading; the manual writes the title, start sections at `##`; topic `two`: a `#` heading; the manual writes the title, start sections at `##`",
  )
}
