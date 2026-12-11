///|
/// `value` written as JSON, then read back.
fn[T : ToJson + @json.FromJson] round_trip(value : T) -> T raise {
  @json.from_json(@json.parse(ToJson::to_json(value).stringify()))
}

///|
fn[T] some(value : T) -> @core.Optional[T] {
  { value: Some(value), }
}

///|
fn[T] none() -> @core.Optional[T] {
  { value: None, }
}

///|
test "a request is its command under `command`, and reads back" {
  let said : @core.Said = {
    date: none(),
    text: "t",
    quote: ["q"],
    source: ["s"],
  }
  let requests : Array[@core.Request] = [
    Doctor,
    Init(stages=["lead"], dry_run=true),
    Write(
      Profile(kind="person", id="li-na", fields=[
        { field: "name", value: "李娜", },
      ]),
      dry_run=false,
    ),
    Write(
      Collect(
        channel="wechat",
        chat="wx",
        by=none(),
        from="2026-12-01",
        until=some("2026-12-02"),
      ),
      dry_run=false,
    ),
    Write(Journal(kind="talk", words=["li-na"], said~), dry_run=false),
    Fmt(dry_run=false),
    Restore(file="f", from="a", to="absent", dry_run=false),
    Check,
    Sync(dry_run=true),
    Show(id="li-na", limit=3),
    Promises(overdue=true, by=some("felix"), date=none()),
    List(kind="deal", stage=some("won"), fields=[{ field: "f", value: "v", }]),
    Quiet(days=30, date=some("2026-12-09")),
    Search(text="x", limit=5),
    Fetch(again=7, whole=true, dry_run=false),
    Candidates(limit=2),
    Glance(chat="wx"),
    Wait(still=20, timeout=60, next="P1"),
    Write(
      Aside(channel="wechat", chat="wx", until=some("2026-12-02")),
      dry_run=false,
    ),
    Missing,
    Offload(dry_run=true),
    File(source="s", file=some("f"), out="o", raw=true),
    Untranscribed,
    Transcript(source="s", text="t", by="b", dry_run=false),
    Pending(chat=none(), limit=9),
  ]
  for request in requests {
    assert_eq(round_trip(request), request)
  }
  assert_eq(
    ToJson::to_json(requests[10]).stringify(),
    "{\"command\":\"promises\",\"overdue\":true,\"by\":\"felix\",\"date\":null}",
  )
}

///|
test "an answer is its fields alone, and reads back" {
  let promised : @core.Promised = {
    promise: "P1",
    date: "2026-12-09",
    from: "felix",
    to: "li-na",
    due: none(),
    overdue: false,
    text: "t",
  }
  let cited : @core.Cited = { file: "f", line: 1, record: "r", }
  let opportunity : @core.Opportunity = {
    chat: "wechat:felix/9@chatroom",
    kind: "create",
    stats: {
      messages: 100,
      senders: 5,
      locations: 0,
      files: 1,
      latest_seq: 120,
      indexed_seq: 0,
    },
    why: "w",
    next: "n",
  }
  let kept : @core.Kept = {
    sha256: "e3",
    size: 5,
    content_type: "image/png",
    name: "",
  }
  let heard : @core.Heard = {
    source: "wechat:felix/wx/1",
    chat: "wechat:felix/wx",
    seq: 1,
    at: "2026-12-09T00:00:00Z",
    sender: "",
    kind: "text",
    text: "t",
    files: [{ file: "1", kept: some(kept), }, { file: "2", kept: none(), }],
    transcripts: ["w"],
    recalled: true,
  }
  let answers : Array[@core.Answer] = [
    Doctor(ledger=some("/l"), who=none(), keys=some("WXREAD_KEYS_FILE"), findings=[
      { finding: "f", fix: "x", },
    ]),
    Wrote(files=["f"], record=some("r"), undo=["u"], readers=some("all")),
    Wrote(files=[], record=none(), undo=[], readers=none()),
    Made(ledger="/l", files=["ledger.kith"]),
    Checked(records=2, messages=3),
    Synced(files=["f"], pulled=1, pushed=2, left=[{ file: "m", size: 9, }]),
    Shown({
      kind: "deal",
      id: "d",
      fields: [{ field: "name", value: "D", }],
      known: [{ field: "f", values: ["v"], date: "2026-12-09", }],
      missing: [{ field: "g", purpose: "p", allowed: ["a"], quoted: true, }],
      stage: some("lead"),
      last_contact: none(),
      promises: [promised],
      chats: [{ chat: "wechat:felix/wx", seq: 4, reviewed: 0, }],
      records: [cited],
    }),
    Listed([
      {
        id: "d",
        name: "D",
        known: [],
        deals: [
          {
            deal: "d",
            stage: some("won"),
            reached: [{ stage: "won", date: "2026-12-09", }],
          },
        ],
      },
    ]),
    Promises([promised]),
    Quiet([{ person: "p", name: "P", last_contact: none(), days: none(), }]),
    Found(
      records=[cited],
      messages=[heard],
      wiki=[{ file: "wiki/a.md", line: 3, text: "t", }],
      total=3,
    ),
    Fetched(
      chats=[{ chat: "c", lines: 2, }],
      failed=[{ what: "c", error: "e", }],
      wiki=[opportunity],
    ),
    Candidates([{ chat: "c", name: "n", }]),
    Glanced(chat="c", [{ at: "a", sender: "s", kind: "text", text: "t", }]),
    Woke(
      Chat({ chat: "c", reviewed: 0, seq: 1, messages: [heard], }, left=3),
      next="",
    ),
    Woke(Reminder(promised), next="P1"),
    Woke(Candidate({ chat: "c", name: "n", }), next="wechat:a/c"),
    Woke(Nothing, next="P1"),
    Missing(missing={ messages: [heard], fix: "x", }, waiting={
      messages: [],
      fix: "y",
    }),
    Offloaded(["media/e3/e3"]),
    File(path="/o", kept, content_type=kept.content_type),
    File(path="/o", kept, content_type="image/png"),
    Untranscribed([heard]),
    Transcribed(some("raw")),
    Transcribed(none()),
    Pending([{ chat: "c", reviewed: 0, seq: 1, messages: [heard], }], left=3, wiki=[]),
    Pending([], left=0, wiki=[opportunity]),
    @core.Answer::faults([
      {
        code: Syntax,
        message: "m",
        fix: "x",
        at: Some({ file: "f", line: 2, also: Some("g"), commit: Some("c"), }),
      },
      { code: Layout, message: "m", fix: "x", at: None, },
    ]),
  ]
  for answer in answers {
    assert_eq(round_trip(answer), answer)
  }
  let json = [ for answer in answers => ToJson::to_json(answer).stringify() ]
  assert_eq(
    json[1],
    "{\"changed\":true,\"files\":[\"f\"],\"record\":\"r\",\"undo\":[\"u\"],\"readers\":\"all\"}",
  )
  assert_eq(json[2], "{\"changed\":false,\"files\":[],\"record\":null}")
  assert_eq(
    ToJson::to_json(@core.Answer::usage("no command `x`")).stringify(),
    "{\"error\":\"no command `x`\",\"faults\":[{\"code\":\"usage\",\"message\":\"no command `x`\",\"fix\":\"run `kith-and-kin --help`, then the command with what it takes\"}]}",
  )
}

///|
test "a refusal exits with its code: a rule of the ledger's is its own" {
  let code = (refusal : @core.Refusal) => refusal.exit_code().get()
  assert_eq((code(Usage), code(Conflict), code(Syntax)), (2, 1, 3))
  assert_eq(code(GroupTwice), 3)
  assert_eq(@core.Answer::usage("x").exit_code().get(), 2)
  assert_eq(@core.Answer::Checked(records=0, messages=0).exit_code().get(), 0)
}
