///|
/// The sample's chat with 张伟 and then these messages, each its sender, its
/// time on 2026-12-09 in UTC and its kind, the sample having 8 lines before.
fn saying(
  messages : Array[(String, String, String)],
  reviewed~ : Int32 = 8,
) -> @ledger.Turn? {
  let files = sample()
  let mut seq = 8
  for message in messages {
    let (sender, at, kind) = message
    seq += 1
    files[raw] = files[raw] +
      "{\"seq\":\{seq},\"line\":\"message\",\"id\":\"m\{seq}\",\"at\":\"2026-12-09T\{at}Z\",\"sender\":{\"id\":\"\{sender}\",\"name\":\"\"},\"kind\":\"\{kind}\",\"text\":\"x\"}\n"
  }
  files[felix] = files[felix].replace(old="to 4 by", new="to \{reviewed} by")
  let ledger = @ledger.Ledger::read(texts(files))
  ledger.turn(ledger.held(zhang().0), sender => sender == "wxid_felix")
}

///|
fn at(time : String) -> Int64 {
  @kith.instant("2026-12-09T\{time}Z").unwrap().1
}

///|
test "a turn is what others said since the member spoke, not reviewed" {
  let them = time => ("wxid_abc123", time, "text")
  let me = time => ("wxid_felix", time, "text")
  let spans = (messages, reviewed) => {
    saying(messages, reviewed~).map(turn => (turn.first, turn.last))
  }
  let three = [them("01:00:00"), them("01:00:05"), them("01:00:10")]
  assert_eq(spans(three, 8), Some((at("01:00:00"), at("01:00:10"))))
  assert_eq(spans(three, 9), Some((at("01:00:05"), at("01:00:10"))))
  assert_eq(spans(three, 11), None)
  assert_eq(spans([], 8), None)
  // The member's own ends it, wherever they sent it from.
  assert_eq(spans([..three, me("01:00:11")], 8), None)
  assert_eq(
    spans([them("01:00:00"), me("01:00:01"), them("01:00:02")], 8),
    Some((at("01:00:02"), at("01:00:02"))),
  )
  // One synced late is where it was sent, not where its line is.
  assert_eq(spans([me("01:00:05"), them("01:00:01")], 8), None)
  assert_eq(spans([("wxid_abc123", "01:00:00", "recall")], 8), None)
}

///|
test "a turn is ready once its chat is still, or went on for two minutes" {
  let ready = last => {
    saying([("a", "01:00:00", "text"), ("a", last, "text")]).unwrap().ready(20)
  }
  assert_eq(ready("01:00:10"), at("01:00:30"))
  assert_eq(ready("01:01:39"), at("01:01:59"))
  assert_eq(ready("01:01:50"), at("01:02:00"))
}

///|
test "a member is reminded of their own promises, once each is due" {
  let files = sample()
  files[felix] = files[felix] +
    (
      #|
      #|2026-12-03 promise P20 felix -> li-na due 2026-12-04T14:00+08:00
      #|  remind her of tomorrow
      #|
      #|2026-12-03 promise P21 felix -> li-na due 2026-12-05T09:00+08:00
      #|  remind her of today
      #|
      #|2026-12-03 promise P22 li-na -> felix due 2026-12-04
      #|  hers
      #|
      #|2026-12-03 promise P23 felix -> li-na
      #|  some day
      #|
    )
  let told = now => {
    [
      for
        one in @ledger.Ledger::read(texts(files)).reminders(
          moment(now),
          @kith.Id::parse("felix").unwrap(),
        ) => one.promise
    ]
  }
  assert_eq(told("2026-12-04T13:59+08:00"), [])
  assert_eq(told("2026-12-04T14:00+08:00"), ["P20"])
  assert_eq(told("2026-12-05T00:00+08:00"), ["P20", "P12ab"])
  assert_eq(told("2026-12-05T09:00+08:00"), ["P20", "P21", "P12ab"])
}

///|
test "a chat set aside is claimed through its day, and registering it ends that" {
  let aside = until => {
    let draft : @core.Draft = Aside(channel="wechat", chat="wxid_lina", until={
      value: until,
    })
    draft
  }
  let (good, _) = wrote(aside(None))
  assert_true(good.after.has_suffix("\naside wechat wxid_lina by felix\n"))
  let (written, files) = wrote(aside(Some("2026-12-20")))
  assert_eq(written.path, "members/felix.kith")
  let claims = who => {
    @ledger.Ledger::read(texts(files)).claims(@kith.Id::parse(who).unwrap())
  }
  let claim = claims("felix")["wxid_lina"]
  assert_eq(
    [
      for on in ["2026-12-19", "2026-12-20", "2026-12-21"] => {
        claim.holds(day(on))
      }
    ],
    [true, true, false],
  )
  assert_true(@ledger.Claim::Aside(None).holds(day("9999-12-31")))
  // Another's chat is theirs to judge; another's group is taken.
  assert_eq(claims("lin").keys().collect(), ["900@chatroom"])
  guard write(
      Collect(
        channel="wechat",
        chat="wxid_lina",
        by={ value: None, },
        from="2026-12-01",
        until={ value: None, },
      ),
      files~,
    )
    is Ok(collected) else {
    fail("refused")
  }
  assert_eq(
    collected.after,
    written.after.replace(
      old="aside wechat wxid_lina by felix until 2026-12-20",
      new="collect wechat wxid_lina by felix from 2026-12-01",
    ),
  )
  files[collected.path] = collected.after
  assert_true(write(aside(None), files~) is Err([{ code: HeldTwice, .. }]))
}
