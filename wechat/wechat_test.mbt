///|
/// The raw line of a message of `kind` whose fields are `said`.
fn line(kind : String, said : Json) -> Json raise {
  let message : Json = {
    "id": "7",
    "at": "2026-12-01T02:00:00Z",
    "sender": null,
    "kind": kind,
    "type": 1,
    "subtype": 0,
    "content": "<xml/>",
  }
  guard message is Object(fields) else { fail("no object") }
  fields[kind] = said
  let page = @wechat.messages({ "messages": [message], "next": null })
  Json::object(page.items[0].lines(Map([]))[0])
}

///|
test "a message's text is what a person would read of it" {
  let ann : Json = { "id": "wxid_ann", "display_name": "Ann" }
  let cases : Array[(String, Json, String)] = [
    (
      "location",
      {
        "latitude": 1.5,
        "longitude": 2,
        "name": "Cafe",
        "address": "1 Main St",
      },
      "Cafe\n1 Main St",
    ),
    ("link", { "to": "music", "title": "Song", "summary": null }, "Song"),
    ("card", { "contact": ann }, "Ann"),
    ("nudge", { "from": ann, "to": ann, "text": "Ann nudged" }, "Ann nudged"),
    (
      "transfer",
      { "amount_fen": 100, "state": "sent", "memo": "lunch" },
      "lunch",
    ),
    ("red_packet", { "amount_fen": null, "state": null, "memo": null }, ""),
    (
      "call",
      { "medium": "voice", "text": "通话时长 01:04" },
      "通话时长 01:04",
    ),
    (
      "solitaire",
      { "title": "Dinner", "entries": [], "text": "#接龙\nDinner\n1. Ann" },
      "#接龙\nDinner\n1. Ann",
    ),
    (
      "note",
      {
        "items": [
          { "kind": "text", "text": { "text": "one" } },
          { "kind": "location", "location": { "name": "Cafe" } },
        ],
      },
      "one\nCafe",
    ),
    (
      "forward",
      {
        "title": "Chat history",
        "messages": [
          { "sender": ann, "content": "hi" },
          { "sender": null, "content": "bye" },
        ],
      },
      "Chat history\nAnn: hi\n: bye",
    ),
    ("image", { "name": "img", "md5": "m" }, ""),
  ]
  for one in cases {
    let (kind, said, text) = one
    guard line(kind, said) is { "text": String(read), "fields": fields, .. } else {
      fail(kind)
    }
    assert_eq((read, fields), (text, said))
  }
  // Nothing parsed, nothing kept.
  assert_true(line("unknown", {}) is { "text": "", "fields"? : None, .. })
}

///|
test "a glimpse of a message is when, who, what kind and what it says" {
  let message : Json = {
    "id": "7",
    "at": "2026-12-01T02:00:00Z",
    "sender": { "id": "wxid_ann", "display_name": "Ann" },
    "kind": "link",
    "link": { "title": "Song", "summary": "A song" },
  }
  let unsigned : Json = {
    "id": "8",
    "at": "2026-12-01T03:00:00Z",
    "sender": null,
    "kind": "text",
    "text": { "text": "hi" },
  }
  let page = @wechat.messages({ "messages": [message, unsigned], "next": null })
  assert_eq(page.items.map(one => one.glimpse()), [
    {
      at: "2026-12-01T02:00:00Z",
      sender: "Ann",
      kind: "link",
      text: "Song\nA song",
    },
    { at: "2026-12-01T03:00:00Z", sender: "", kind: "text", text: "hi", },
  ])
}

///|
test "an answer that is not as wxread's help says is named, not guessed" {
  let cases : Array[(Json, String)] = [
    ({ "messages": [] }, "next"),
    ({ "next": null }, "messages"),
    (
      { "messages": [{ "id": "1", "kind": "text", "at": "x" }], "next": null },
      "text",
    ),
    (
      {
        "messages": [{ "id": "1", "kind": "text", "at": "x", "text": "hi" }],
        "next": null,
      },
      "text",
    ),
  ]
  for one in cases {
    let (answer, missing) = one
    let why = try {
      @wechat.messages(answer) |> ignore
      ""
    } catch {
      Unread(why) => why
    }
    assert_true(why.contains("`\{missing}`"), msg=why)
  }
}

///|
test "a wxgf image's HEVC stream begins at its first VPS" {
  let stream : Bytes = b"\x00\x00\x00\x01\x40\x01\x0c\x00\x00\x00\x01\x42"
  let wxgf = Bytes::from_array([..b"wxgf\x01\x00\x00\x01\x40", ..stream])
  // A VPS's first bytes, but not all of them, before the stream.
  assert_eq(@wechat.hevc_of(wxgf).map(view => view.to_owned()), Some(stream))
  assert_true(@wechat.hevc_of(b"wxgf\x01\x02\x03") is None)
  let png = Bytes::from_array([..b"\x89PNG", ..stream])
  assert_true(@wechat.hevc_of(png) is None)
}
