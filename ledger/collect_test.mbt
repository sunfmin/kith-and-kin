///|
/// The chat of the sample with 张伟, and its raw files.
fn zhang() -> (@kith.Chat, Array[@ledger.Text]) {
  let files = texts(sample()).filter(text => {
    text.0.has_prefix("raw/wechat/felix/wxid_abc123/")
  })
  (@kith.Chat::parse("wechat:felix/wxid_abc123").unwrap(), files)
}

///|
/// A message line without its `seq`.
fn told(id : String, at : String) -> Map[String, Json] {
  {
    "line": "message",
    "id": id,
    "at": at,
    "sender": null,
    "kind": "image",
    "text": "",
    "files": [id],
  }
}

///|
test "lines added across months are written so that a kill leaves no gap" {
  let (chat, files) = zhang()
  let lines = [
    told("a", "2026-11-30T23:30:00Z"),
    told("b", "2026-11-30T23:40:00Z"),
    told("c", "2026-12-07T00:00:00Z"),
    told("a", "2026-11-30T23:30:00Z"),
    @ledger.raw_line("recalled", "a", Map([])),
    @ledger.raw_line("recalled", "a", Map([])),
    @ledger.raw_line("recalled", "nobody", Map([])),
  ]
  guard @ledger.add(files, chat, lines) is Ok(added) else { fail("refused") }
  assert_eq(added.lines, 4)
  assert_eq(added.files.map(text => text.0[text.0.length() - 13:].to_owned()), [
    "2026-11.jsonl", "2026-12.jsonl", "2026-11.jsonl",
  ])
  // After each write, the chat is whole.
  let now = Map::from_array(files)
  let seqs = [
    for text in added.files => {
      now[text.0] = text.1
      let ledger = @ledger.Ledger::read(now.to_array())
      assert_false(
        ledger.faults().any(fault => fault.code is (RawSeq | RawLine)),
      )
      ledger.held(chat).last
    }
  ]
  assert_eq(seqs, [10, 11, 12])
  guard @ledger.add(now.to_array(), chat, lines) is Ok(again) else {
    fail("refused")
  }
  assert_eq((again.lines, again.files.length()), (0, 0))
}

///|
test "a line the raw files cannot hold is refused, and so is a chat with a fault" {
  let (chat, files) = zhang()
  guard @ledger.add(files, chat, [told("a", "yesterday")]) is Err([fault]) else {
    fail("added")
  }
  assert_eq(fault.code, WxreadFailed)
  let torn = files.map(text => (text.0, text.1 + "{"))
  guard @ledger.add(torn, chat, []) is Err([fault, ..]) else { fail("added") }
  assert_eq(fault.code, RawLine)
}

///|
test "what is read again begins days before the newest, never before the first day" {
  let (chat, files) = zhang()
  let spans = (more, from, to, again) => {
    guard @ledger.add(files, chat, more) is Ok(added) else { fail("refused") }
    let now = Map::from_array([..files, ..added.files])
    @ledger.Ledger::read(now.to_array())
    .held(chat)
    .spans({ from, to, }, again)
    .map(span => "\{span.from} \{span.to.unwrap_or("-")}")
  }
  // The newest the sample holds was sent on 6 December.
  let first = "2026-11-01T16:00:00Z"
  assert_eq(spans([], first, None, Some(7)), ["2026-11-29T00:00:00Z -"])
  assert_eq(spans([], first, None, None), ["\{first} -"])
  let late = "2026-12-01T16:00:00Z"
  assert_eq(spans([], late, None, Some(7)), ["\{late} -"])
  let end = Some("2026-12-02T16:00:00Z")
  assert_eq(spans([], first, end, Some(1)), [])
  // Each earlier day with a file to come, once, within what was agreed.
  let lacking = [
    told("a", "2026-11-01T10:00:00Z"),
    told("b", "2026-11-01T17:00:00Z"),
    told("c", "2026-11-20T10:00:00Z"),
    told("d", "2026-11-20T11:00:00Z"),
  ]
  assert_eq(spans(lacking, first, None, Some(7)), [
    "2026-11-01T16:00:00Z 2026-11-02T00:00:00Z", "2026-11-20T00:00:00Z 2026-11-21T00:00:00Z",
    "2026-11-29T00:00:00Z -",
  ])
}

///|
test "a store's address has the bucket once, and the prefix" {
  let address = (fields : String) => {
    let config = "ledger\n  stage  lead\n\nstore\n  region  r\n  bucket  b\n\{fields}"
    @ledger.Ledger::read([("ledger.kith", config)])
    .store()
    .map(store => store.address)
  }
  assert_eq(
    address("  endpoint  https://s3.example.com/\n  prefix  team/one/\n"),
    Some("https://s3.example.com/b/team/one"),
  )
  assert_eq(
    address("  endpoint  https://b.oss.example.com\n"),
    Some("https://b.oss.example.com"),
  )
  assert_eq(@ledger.Ledger::read([]).store() is None, true)
}
