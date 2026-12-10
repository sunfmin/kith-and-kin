///|
let group_raw : String = "raw/wechat/felix/900@chatroom/2026-12.jsonl"

///|
/// The sample with the group grown by `count` text messages, from `senders`
/// senders in turn, `shared` locations and `files` files, after its line 1.
fn grown(
  count : Int32,
  senders : Int32,
  shared~ : Int32 = 0,
  files~ : Int32 = 0,
) -> Map[String, String] {
  let sent = files
  let files = sample()
  let lines = StringBuilder()
  let mut seq = 1
  for i in 0..<(count + shared + sent) {
    seq += 1
    let who = "wxid_\{i % senders}"
    let kind = if i < shared {
      "location"
    } else if i < shared + sent {
      "file"
    } else {
      "text"
    }
    lines.write_string(
      "{\"seq\":\{seq},\"line\":\"message\",\"id\":\"g\{seq}\",\"at\":\"2026-12-01T02:00:00Z\",\"sender\":{\"id\":\"\{who}\",\"name\":\"\{who}\"},\"kind\":\"\{kind}\",\"text\":\"坏了怎么修\"}\n",
    )
  }
  files[group_raw] = lines.to_string()
  files
}

///|
/// What `wiki` answers of these files, each `kind chat messages/senders/
/// locations/files latest indexed`.
fn wiki(files : Map[String, String]) -> Array[String] raise {
  [
    for one in @ledger.Ledger::read(texts(files)).wiki(_ => true) => {
      let s = one.stats
      assert_eq(one.next, "kith-and-kin help wiki")
      "\{one.kind} \{one.chat} \{s.messages}/\{s.senders}/\{s.locations}/\{s.files} \{s.latest_seq} \{s.indexed_seq}"
    }
  ]
}

///|
test "a large group no index names is one to create; a small chat is none" {
  assert_eq(wiki(sample()), [])
  // 100 messages from 5 senders, beside the first one's sender.
  assert_eq(wiki(grown(99, 5)), [
    "create wechat:felix/900@chatroom 100/6/0/0 100 0",
  ])
  assert_eq(wiki(grown(98, 5)), [])
  assert_eq(wiki(grown(150, 3)), [])
  // Few messages, many places shared.
  assert_eq(wiki(grown(0, 1, shared=5)), [
    "create wechat:felix/900@chatroom 6/2/5/0 6 0",
  ])
  assert_eq(wiki(grown(0, 1, shared=4)), [])
  // Locations and files count together.
  assert_eq(wiki(grown(0, 1, shared=3, files=2)), [
    "create wechat:felix/900@chatroom 6/2/3/2 6 0",
  ])
}

///|
test "a chat the index holds to its last line is none, until it grows" {
  let files = grown(99, 5)
  files[@ledger.wiki_index] = (
    #|# Wiki
    #|
    #|- `wechat:felix/900@chatroom` seq 100: [troubleshooting](troubleshooting.md)
    #|
  )
  assert_eq(wiki(files), [])
  files[@ledger.wiki_index] = files[@ledger.wiki_index].replace(
    old="seq 100",
    new="seq 60",
  )
  assert_eq(wiki(files), ["update wechat:felix/900@chatroom 100/6/0/0 100 60"])
  // Two spaces before the seq hold it all the same.
  files[@ledger.wiki_index] = files[@ledger.wiki_index].replace(
    old="seq 60",
    new="seq  100",
  )
  assert_eq(wiki(files), [])
  // Named with no seq, it holds nothing yet; small, it is updated all the same.
  files[@ledger.wiki_index] = "- wechat:felix/wxid_abc123, 张伟\n"
  assert_eq(wiki(files), [
    "update wechat:felix/wxid_abc123 5/2/0/0 8 0", "create wechat:felix/900@chatroom 100/6/0/0 100 0",
  ])
}

///|
test "rule 3: a source a wiki page cites is a message of the raw files" {
  let files = sample()
  files["wiki/troubleshooting.md"] = (
    #|# Troubleshooting
    #|
    #|- Budget comes in January (wechat:felix/wxid_abc123/7312345).
    #|- The fix: see `wechat:felix/wxid_abc123/7312340` and https://example.com/a/b.
    #|
  )
  let faults = @ledger.Ledger::read(texts(files)).faults()
  assert_eq(
    [
      for fault in faults => {
        let at = fault.at.unwrap()
        "\{@help.Table::code(fault.code)} \{at.file}:\{at.line} \{fault.message} \{at.also.unwrap_or("")}"
      }
    ],
    [
      "no_source wiki/troubleshooting.md:4 no message of the raw files is `wechat:felix/wxid_abc123/7312340` raw/wechat/felix/wxid_abc123",
    ],
  )
}

///|
test "search finds the wiki's lines too, whatever their case" {
  let files = sample()
  files["wiki/a.md"] = "# 合同\n\nno ABC here: abc\n"
  guard @ledger.Ledger::read(texts(files)).search("abc", 10)
    is Found(wiki~, total~, ..) else {
    fail("nothing")
  }
  assert_eq([ for one in wiki => "\{one.file}:\{one.line} \{one.text}" ], [
    "wiki/a.md:3 no ABC here: abc",
  ])
  assert_eq(total, 2)
}
