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
