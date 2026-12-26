///|
test "an answer in words is its fields, no `\\n` escaped, a refusal its error and fix lines" {
  assert_eq(
    @core.Answer::Doctor(ledger=some("/l"), who=none(), keys=none(), findings=[
      { finding: "two\nlines", fix: "x", },
    ]).words(),
    "ledger: /l\nmember: none\nwxread_keys: none\nfindings:\n  - finding:\n      two\n      lines\n    fix: x",
  )
  assert_eq(
    @core.Answer::usage("no command `x`").words(),
    "error: no command `x`\nfix: run `kith-and-kin --help`, then the command with what it takes",
  )
}

///|
test "a fault of a file says in words where it is, and what else it is about" {
  let fault : @core.Fault = {
    code: Unknown,
    message: "no company `acme`",
    fix: "make it",
    at: Some({
      file: "people/li-na.kith",
      line: 2,
      also: Some("companies/acme.kith"),
      commit: Some("abc123"),
    }),
  }
  let plain : @core.Fault = { ..fault, message: "two\nlines", at: None, }
  assert_eq(
    @core.Answer::faults([fault, plain]).words(),
    "error: people/li-na.kith:2: no company `acme`\nalso: companies/acme.kith\ncommit: abc123\nfix: make it\nerror:\n  two\n  lines\nfix: make it",
  )
}

///|
test "a ledger with no fault is a sentence" {
  assert_eq(
    @core.Answer::Checked(records=12, messages=340).words(),
    "no fault in 12 records and 340 messages",
  )
}
