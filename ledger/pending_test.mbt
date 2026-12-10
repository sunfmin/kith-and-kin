///|
/// What `pending` answers of the sample, each chat as `chat reviewed..seq
/// sources`, and how many lines are left past `limit`.
fn pending(only : String?, limit : Int32) -> (Array[String], Int32) raise {
  let only = only.map(chat => @kith.Chat::parse(chat).unwrap())
  guard @ledger.Ledger::read(texts(sample())).pending(only, limit)
    is Pending(found, left~, ..) else {
    fail("no pending")
  }
  let chats = [
    for one in found => {
      let sources = one.messages.iter().map(heard => heard.source).join(" ")
      "\{one.chat} \{one.reviewed}..\{one.seq} \{sources}"
    }
  ]
  (chats, left)
}

///|
test "pending answers the lines after the last reviewed, at most limit, and counts the rest" {
  // The chat with 张伟 is reviewed to 4; its lines 5 and 6 are one message
  // and its recall, 7 the message synced late, 8 a notice. A page that ends
  // in the group leaves its line to the next.
  assert_eq(
    pending(None, 10),
    (
      [
        "wechat:felix/wxid_abc123 4..8 wechat:felix/wxid_abc123/7312347 wechat:felix/wxid_abc123/7312349 wechat:felix/wxid_abc123/x1",
        "wechat:felix/900@chatroom 0..1 wechat:felix/900@chatroom/88",
      ],
      0,
    ),
  )
  assert_eq(
    pending(None, 2),
    (["wechat:felix/wxid_abc123 4..6 wechat:felix/wxid_abc123/7312347"], 3),
  )
  assert_eq(pending(None, 0), ([], 5))
  assert_eq(
    pending(Some("wechat:felix/wxid_abc123"), 3),
    (
      [
        "wechat:felix/wxid_abc123 4..7 wechat:felix/wxid_abc123/7312347 wechat:felix/wxid_abc123/7312349",
      ],
      1,
    ),
  )
}

///|
/// The sample with the group's November grown by a voice message WeChat did
/// not hold the file of (seq 2), and a file of `size` bytes kept (seq 3, 4).
fn lacking(config : String, size : Int64) -> @ledger.Ledger {
  let files = sample()
  files["ledger.kith"] = files["ledger.kith"] + config
  files["raw/wechat/felix/900@chatroom/2026-11.jsonl"] = files["raw/wechat/felix/900@chatroom/2026-11.jsonl"] +
    "{\"seq\":2,\"line\":\"message\",\"id\":\"89\",\"at\":\"2026-11-10T03:00:00Z\",\"sender\":{\"id\":\"wxid_lina\",\"name\":\"李娜\"},\"kind\":\"voice\",\"text\":\"\",\"files\":[\"89\"]}\n" +
    "{\"seq\":3,\"line\":\"message\",\"id\":\"90\",\"at\":\"2026-11-10T04:00:00Z\",\"sender\":{\"id\":\"wxid_lina\",\"name\":\"李娜\"},\"kind\":\"video\",\"text\":\"\",\"files\":[\"90\"]}\n" +
    "{\"seq\":4,\"line\":\"file\",\"of\":\"90\",\"file\":\"90\",\"sha256\":\"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855\",\"size\":\{size},\"content_type\":\"video/mp4\",\"name\":\"v.mp4\"}\n"
  @ledger.Ledger::read(texts(files))
}

///|
/// What `missing` answers, each list as `sources -> fix`.
fn missing(ledger : @ledger.Ledger, here : Array[String]) -> Array[String] {
  guard ledger.missing(@kith.Id::parse("felix").unwrap(), here~)
    is Missing(missing~, waiting~) else {
    abort("no missing")
  }
  [
    for one in [missing, waiting] => {
      let sources = one.messages.iter().map(heard => heard.source).join(" ")
      "\{sources} -> \{one.fix}"
    }
  ]
}

///|
test "missing names the files WeChat lacked, and those too large for git until offloaded" {
  let fetch = "open the message in WeChat on this Mac, which downloads its file (play a voice message), then run `kith-and-kin fetch`"
  let big = 50L * 1048576L + 1L
  let store = "\nstore\n  endpoint  https://s3.example.com\n  region  r\n  bucket  b\n"
  let path = @ledger.media_path(
    "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  )
  // A file within git's limit waits for nothing.
  assert_eq(missing(lacking("", 50L * 1048576L), []), [
    "wechat:felix/900@chatroom/89 -> \{fetch}",
    " -> add a `store` to `ledger.kith` (`kith-and-kin help format`), then run `kith-and-kin offload`",
  ])
  // With no store, a file past it waits for one.
  assert_eq(
    missing(lacking("", big), [])[1],
    "wechat:felix/900@chatroom/90 -> add a `store` to `ledger.kith` (`kith-and-kin help format`), then run `kith-and-kin offload`",
  )
  // With a store, it waits only while this machine still holds it.
  assert_eq(
    missing(lacking(store, big), [path])[1],
    "wechat:felix/900@chatroom/90 -> run `kith-and-kin offload`",
  )
  assert_eq(
    missing(lacking(store, big), [])[1],
    " -> run `kith-and-kin offload`",
  )
  // git-limit raises the limit.
  assert_eq(
    missing(lacking("  git-limit  100 MiB\n", big), [])[1].has_prefix(" -> "),
    true,
  )
}

///|
test "untranscribed is the voice messages with no words, of the chats a member collects" {
  let heard = (ledger : @ledger.Ledger, by : String) => {
    guard ledger.untranscribed(@kith.Id::parse(by).unwrap())
      is Untranscribed(found) else {
      abort("no untranscribed")
    }
    found.iter().map(heard => heard.source).collect()
  }
  // The sample's voice message has its transcript.
  assert_eq(heard(@ledger.Ledger::read(texts(sample())), "felix"), [])
  assert_eq(heard(lacking("", 0L), "felix"), ["wechat:felix/900@chatroom/89"])
  assert_eq(heard(lacking("", 0L), "lin"), [])
}
