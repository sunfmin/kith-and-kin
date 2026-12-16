///|
fn said(
  text : String,
  quote~ : FixedArray[String] = [],
  source~ : FixedArray[String] = [],
) -> @core.Said {
  { date: { value: None, }, text, quote, source, }
}

///|
/// What `draft` leaves of the sample, written by `who` on 2026-12-09.
fn write(
  draft : @core.Draft,
  files~ : Map[String, String] = sample(),
  who~ : String = "felix",
) -> Result[@ledger.Written, Array[@core.Fault]] {
  @ledger.write(
    texts(files),
    draft,
    email=Some("\{who}@example.com"),
    today=day("2026-12-09"),
  )
}

///|
/// The one fault `draft` is refused for, as `code file:line message -> fix`.
fn refused(draft : @core.Draft, who~ : String = "felix") -> String raise {
  guard write(draft, who~) is Err([fault]) else { fail("not one fault") }
  let at = fault.at.map_or("", at => " \{at.file}:\{at.line}")
  "\{@help.Table::code(fault.code)}\{at} \{fault.message} -> \{fault.fix}"
}

///|
/// The sample once `draft` is written, which must leave it with no fault and
/// change nothing when it is written again.
fn wrote(draft : @core.Draft) -> (@ledger.Written, Map[String, String]) raise {
  guard write(draft) is Ok(first) else { fail("refused") }
  let files = sample()
  files[first.path] = first.after
  assert_eq(@ledger.Ledger::read(texts(files)).faults(), [])
  guard write(draft, files~) is Ok(again) else { fail("refused again") }
  assert_eq(again.before, Some(again.after))
  assert_eq(again.record, first.record)
  (first, files)
}

///|
test "a record goes at the end of its writer's month, once" {
  let (talk, _) = wrote(
    Journal(
      kind="talk",
      words=["zhang-wei"],
      said=said("\nsource of it all\n\n  by phone \n", quote=["合同也发"], source=[
        "wechat:felix/wxid_abc123/7312346",
      ]),
    ),
  )
  assert_eq(talk.path, "journal/2026/12/felix.kith")
  assert_true(talk.after.has_prefix(sample()[talk.path]))
  inspect(
    talk.record,
    content=(
      #|2026-12-09 talk zhang-wei by felix
      #|  \source of it all
      #|  \
      #|  \  by phone
      #|  > 合同也发
      #|  source wechat:felix/wxid_abc123/7312346
      #|
    ),
  )
}

///|
test "each kind of the journal's records is written" {
  let record = (kind, words, text) => {
    wrote(Journal(kind~, words~, said=said(text))).0.record
  }
  assert_eq(
    record("fact", ["acme"], "x"),
    "2026-12-09 fact acme by felix\n  x\n",
  )
  assert_eq(record("done", ["P12ab"], ""), "2026-12-09 done P12ab\n")
  assert_eq(record("drop", ["P7"], "x"), "2026-12-09 drop P7\n  x\n")
  assert_eq(
    record("stage", ["acme-2027", "lead"], ""),
    "2026-12-09 stage acme-2027 lead by felix\n",
  )
  assert_eq(
    record("reviewed", ["wechat:felix/wxid_abc123", "8"], ""),
    "2026-12-09 reviewed wechat:felix/wxid_abc123 to 8 by felix\n",
  )
}

///|
test "a promise's id is made from what it says" {
  let promise = words => {
    let (written, _) = wrote(Journal(kind="promise", words~, said=said("x")))
    let words = written.record.split(" ").to_array()
    (words[2].to_owned(), written.record)
  }
  let (one, record) = promise(["felix", "li-na", "2026-12-20"])
  assert_eq(
    record,
    "2026-12-09 promise \{one} felix -> li-na due 2026-12-20\n  x\n",
  )
  assert_eq(one.length(), 6)
  assert_true(promise(["felix", "li-na"]).0 != one)
  // One whose id another promise holds gets a longer one.
  let files = sample()
  files["journal/2026/12/lin.kith"] = files["journal/2026/12/lin.kith"].replace_all(
    old="P7",
    new=one,
  )
  let draft : @core.Draft = Journal(
    kind="promise",
    words=["felix", "li-na", "2026-12-20"],
    said=said("x"),
  )
  guard write(draft, files~) is Ok(written) else { fail("refused") }
  assert_true(written.record.has_prefix("2026-12-09 promise \{one}"))
  assert_true(!written.record.has_prefix("2026-12-09 promise \{one} "))
}

///|
test "a write that would break a rule is refused as check would name it" {
  let journal = (kind, words, said) => refused(Journal(kind~, words~, said~))
  let source : FixedArray[String] = ["wechat:felix/wxid_abc123/7312345"]
  assert_true(
    journal("talk", ["zhang-wei"], said("x", quote=["二月"], source~)).has_prefix(
      "not_verbatim journal/2026/12/felix.kith:20 `二月` is not",
    ),
  )
  assert_true(
    journal("talk", ["wang"], said("x")).has_prefix(
      "no_profile journal/2026/12/felix.kith:18 no person is `wang`",
    ),
  )
  assert_true(journal("done", ["P9"], said("")).has_prefix("not_open "))
  assert_true(
    journal("stage", ["acme-2027", "won"], said("")).has_prefix("no_stage "),
  )
  assert_true(journal("talk", ["zhang-wei"], said("")).has_prefix("syntax "))
  // A word with a space in it is one word, never two of the header.
  assert_true(
    journal("talk", ["li-na by lin"], said("x")).has_prefix(
      "syntax `li-na by lin` is not an id",
    ),
  )
}

///|
test "a fault that was there refuses no write, one in the same file does" {
  let files = sample()
  files["people/li-na.kith"] = "person li-na\n  name  Li\n  company  nowhere\n"
  let draft : @core.Draft = Journal(kind="fact", words=["acme"], said=said("x"))
  assert_true(write(draft, files~) is Ok(_))
  files["journal/2026/12/felix.kith"] = "nonsense\n"
  assert_true(write(draft, files~) is Err([{ code: Syntax, .. }]))
}

///|
test "a profile is made, and its given fields replaced in place" {
  let given = (field, value) => {
    let given : @core.Given = { field, value, }
    given
  }
  let (made, _) = wrote(
    Profile(kind="person", id="wu", fields=[
      given("name", "吴"),
      given("wechat", "wx1"),
      given("wechat", "wx2"),
    ]),
  )
  assert_eq(made.before, None)
  assert_eq(
    made.after,
    "person wu\n  name    吴\n  wechat  wx1\n  wechat  wx2\n",
  )
  let files = sample()
  files["people/li-na.kith"] = "; met in Ningbo\nperson li-na\n  name  李娜\n  ; her second phone\n  wechat  wxid_lina\n  wechat  wxid_2\n"
  let draft : @core.Draft = Profile(kind="person", id="li-na", fields=[
    given("name", "李娜娜"),
    given("company", "acme"),
    given("wechat", "wxid_2"),
  ])
  guard write(draft, files~) is Ok(edited) else { fail("refused") }
  inspect(
    edited.after,
    content=(
      #|; met in Ningbo
      #|person li-na
      #|  name     李娜娜
      #|  ; her second phone
      #|  wechat   wxid_2
      #|  company  acme
      #|
    ),
  )
  guard write(
      Profile(kind="person", id="zhang-wei", fields=[given("company", "")]),
    )
    is Ok(cleared) else {
    fail("refused")
  }
  assert_true(!cleared.after.contains("company"))
  assert_true(
    refused(Profile(kind="person", id="wu", fields=[])).has_prefix(
      "syntax the `person` has no `name`",
    ),
  )
}

///|
test "a chat is registered by the member who collects it, and changed in place" {
  let collect = (by, until) => {
    let draft : @core.Draft = Collect(
      channel="wechat",
      chat="wxid_lina",
      by={ value: by, },
      from="2026-12-01",
      until={ value: until, },
    )
    draft
  }
  let (first, files) = wrote(collect(Some("felix"), None))
  assert_eq(first.path, "members/felix.kith")
  guard write(collect(None, Some("2026-12-31")), files~) is Ok(ended) else {
    fail("refused")
  }
  assert_eq(
    ended.after,
    first.after.replace(
      old="wxid_lina by felix from 2026-12-01",
      new="wxid_lina by felix from 2026-12-01 until 2026-12-31",
    ),
  )
  inspect(
    refused(collect(Some("lin"), None)),
    content=(
      #|not_yours `lin` is not the member running this, `felix` -> `lin` runs `kith-and-kin collect` in their own clone: only they can agree to share their chat
    ),
  )
}

///|
test "who the git email names writes the record, and no one else" {
  // A new member is whoever runs the tool, unless an email is given.
  guard write(
      Profile(kind="member", id="wu", fields=[{ field: "name", value: "Wu", }]),
      who="wu",
    )
    is Ok(wu) else {
    fail("refused")
  }
  assert_eq(wu.after, "member wu\n  name   Wu\n  email  wu@example.com\n")
  assert_eq(ledger().who("Lin@Example.com"), @kith.Id::parse("lin"))
  assert_eq(ledger().who("x@example.com"), None)
  let draft : @core.Draft = Journal(kind="fact", words=["acme"], said=said("x"))
  assert_true(refused(draft, who="wu").has_prefix("no_member "))
}

///|
test "fmt lays out what reads, and refuses what does not" {
  let files = sample()
  files["companies/acme.kith"] = ";c\ncompany acme\n name Acme"
  guard @ledger.layout(texts(files)) is Ok([one]) else { fail("not one file") }
  assert_eq(one.after, ";c\ncompany acme\n  name  Acme\n")
  files["ledger.kith"] = "ledgre\n"
  assert_true(@ledger.layout(texts(files)) is Err([{ code: Syntax, .. }]))
}

///|
test "the chats a draft needs are those its sources and its header name" {
  let chats = draft => @ledger.chats(draft).map(chat => "\{chat}")
  assert_eq(
    chats(
      Journal(
        kind="fact",
        words=["li-na"],
        said=said("x", source=["wechat:felix/wxid_lina/1", "a phone call"]),
      ),
    ),
    ["wechat:felix/wxid_lina"],
  )
  assert_eq(
    chats(
      Journal(
        kind="reviewed",
        words=["wechat:felix/wxid_lina", "2"],
        said=said(""),
      ),
    ),
    ["wechat:felix/wxid_lina"],
  )
  assert_eq(chats(Aside(channel="wechat", chat="x", until={ value: None, })), [])
}
