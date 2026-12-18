///|
test "a path is the ledger's file only where its parts name one" {
  let sha = "ab" + "0".repeat(62)
  let cases : Array[(String, Bool)] = [
    ("raw/wechat/felix/wxid_ann/2026-12.jsonl", true),
    ("raw/wechat/felix/wxid_ann/2026-13.jsonl", false),
    ("raw/wechat/felix/wxid_ann/2026-12.txt", false),
    ("raw/WeChat/felix/wxid_ann/2026-12.jsonl", false),
    ("media/ab/\{sha}", true),
    ("media/cd/\{sha}", false),
    ("media/ab/\{sha.to_upper()}", false),
    ("media/ab/c/\{sha}", false),
  ]
  for one in cases {
    let (path, kept) = one
    assert_eq(@ledger.Place::of(path) is Some(_), kept, msg=path)
  }
  assert_true(@ledger.Place::of("media/ab/\{sha}") is Some(Media))
  assert_true(
    @ledger.Place::of("raw/wechat/felix/wxid_ann/2026-12.jsonl")
    is Some(Raw(_, "2026-12")),
  )
}
