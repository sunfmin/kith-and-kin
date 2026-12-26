///|
async test "a command answers in words, and with --json, before it or after, in one JSON object" {
  team((felix, _) => {
    let (code, out) = felix.spawn(felix.exe, ["check"])
    assert_eq((code, out), (0, "no fault in 5 records and 3 messages\n"))
    let json = felix.answer(["check"])
    assert_eq(json.0, 0)
    assert_eq(@json.parse(json.1), {
      "checked": { "records": 5, "messages": 3 },
    })
    assert_eq(felix.spawn(felix.exe, ["check", "--json"]), json)
  })
}

///|
async test "a refusal in words is an error and a fix line for each fault, where it is named, the exit code --json's" {
  team((felix, _) => {
    felix.put("people/li-na.kith", "person li-na\n  company  acme\n")
    let (code, out) = felix.spawn(felix.exe, ["check"])
    let (asked, json) = felix.answer(["check"])
    assert_eq(code, asked)
    assert_true(code != 0)
    let answer : @core.Answer = @json.from_json(@json.parse(json))
    guard answer is Refused(faults~, ..) else { fail(json) }
    let begins = word => {
      out.split("\n").filter(line => line.has_prefix(word)).count()
    }
    assert_eq(begins("error: people/li-na.kith:"), faults.length())
    assert_eq(begins("fix: "), faults.length())
  })
}

///|
async test "arguments that do not parse are refused in words, exit 2" {
  let (code, out, err) = run(["nosuch"], words=true)
  assert_eq((code, err), (2, ""))
  assert_true(out.has_prefix("error: "), msg=out)
  assert_true(
    out.has_suffix(
      "\nfix: run `\{@core.binary} --help`, then the command with what it takes\n",
    ),
    msg=out,
  )
}
