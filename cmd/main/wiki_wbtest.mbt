///|
let group : String = "wechat:felix/900@chatroom"

///|
/// `count` raw lines of the group from `seq` on, five senders in turn.
fn group_lines(seq : Int32, count : Int32) -> String {
  let lines = StringBuilder()
  for i in 0..<count {
    let at = seq + i
    let who = "wxid_\{at % 5}"
    lines.write_string(
      "{\"seq\":\{at},\"line\":\"message\",\"id\":\"g\{at}\",\"at\":\"2026-12-05T02:00:00Z\",\"sender\":{\"id\":\"\{who}\",\"name\":\"\{who}\"},\"kind\":\"text\",\"text\":\"逆变器 reset \{at}\"}\n",
    )
  }
  lines.to_string()
}

///|
async test "a large group is a wiki to create, then to update once it grows" {
  team((felix, lin) => {
    let raw = "raw/wechat/felix/900@chatroom/2026-12.jsonl"
    felix.ok(["collect", "wechat", "900@chatroom", "--from", "2026-12-01"])
    |> ignore
    felix.put(raw, group_lines(1, 100))
    let pending = felix.ok(["pending", "--limit", "1"])
    assert_true(
      pending
      is {
        "wiki_opportunities": [
          {
            "chat": String(chat),
            "kind": "create",
            "stats": {
              "messages": 100,
              "senders": 5,
              "locations": 0,
              "files": 0,
              "latest_seq": 100,
              "indexed_seq": 0,
              ..
            },
            "why": String(_),
            "next": "kith-and-kin help wiki",
            ..
          },
        ],
        ..
      } &&
      chat == group,
      msg=pending.stringify(),
    )
    // The chat with 李娜 is small, and asked for alone, the group is not.
    assert_true(
      felix.ok(["pending", "--chat", "wechat:felix/wxid_lina"])
      is { "wiki_opportunities": [], .. },
    )
    // The pages, each fact with its source, and the index.
    felix.put(
      "wiki/inverter.md", "# Inverter\n\n- Reset it with the red switch (wechat:felix/900@chatroom/g7).\n",
    )
    felix.put(
      "wiki/INDEX.md",
      "# Wiki\n\n- `\{group}` seq 100: [inverter](inverter.md)\n",
    )
    assert_true(felix.ok(["pending"]) is { "wiki_opportunities": [], .. })
    felix.ok(["check"]) |> ignore
    let found = felix.ok(["search", "RED SWITCH"])
    assert_true(
      found
      is {
        "wiki": [
          { "file": "wiki/inverter.md", "line": 3, "text": String(_), .. },
        ],
        "total": 1,
        ..
      },
      msg=found.stringify(),
    )
    // A page that cites a message there is not.
    felix.put(
      "wiki/inverter.md", "# Inverter\n\n- Reset it with the red switch (wechat:felix/900@chatroom/g700).\n",
    )
    let fault = felix.refused(["check"])
    assert_eq(fault.code, NoSource)
    assert_eq(
      fault.at.map(at => (at.file, at.line)),
      Some(("wiki/inverter.md", 3)),
    )
    assert_eq(felix.refused(["sync"]).code, NoSource)
    felix.put(
      "wiki/inverter.md", "# Inverter\n\n- Reset it with the red switch (wechat:felix/900@chatroom/g7).\n",
    )
    // Sync carries the pages; a file in wiki/ that is none stays here.
    felix.put("wiki/draft.txt", "not yet")
    let synced = felix.ok(["sync"])
    guard synced is { "committed": Array(committed), "changed": true, .. } else {
      fail(synced.stringify())
    }
    assert_true(
      committed.contains(Json::string("wiki/INDEX.md")) &&
      committed.contains(Json::string("wiki/inverter.md")) &&
      !committed.contains(Json::string("wiki/draft.txt")),
      msg=synced.stringify(),
    )
    lin.ok(["sync"]) |> ignore
    assert_eq(lin.read("wiki/inverter.md"), felix.read("wiki/inverter.md"))
    // The group grows past the index's seq.
    felix.put(raw, felix.read(raw) + group_lines(101, 3))
    let grown = felix.ok(["pending", "--chat", group])
    assert_true(
      grown
      is {
        "wiki_opportunities": [
          {
            "kind": "update",
            "stats": { "latest_seq": 103, "indexed_seq": 100, .. },
            ..
          },
        ],
        ..
      },
      msg=grown.stringify(),
    )
  })
}

///|
async test "fetch answers the chats fetched that are worth wiki pages" {
  wechat(world => {
    let { felix, .. } = world
    let first = felix.ok(["fetch"])
    assert_true(
      first is { "changed": true, "wiki_opportunities": [], .. },
      msg=first.stringify(),
    )
    felix.put("wiki/INDEX.md", "- \{lina} seq 5\n")
    // A large group of another member's is none of this fetch's.
    felix.put("raw/wechat/lin/900@chatroom/2026-12.jsonl", group_lines(1, 100))
    let again = felix.ok(["fetch"])
    assert_true(
      again
      is {
        "changed": false,
        "wiki_opportunities": [
          {
            "chat": String(chat),
            "kind": "update",
            "stats": { "latest_seq": 20, "indexed_seq": 5, .. },
            ..
          },
        ],
        ..
      } &&
      chat == lina,
      msg=again.stringify(),
    )
  })
}
