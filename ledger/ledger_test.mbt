///|
/// A ledger of two members that keeps every rule: a chat with a person, with
/// a message synced late (7312349), a voice message and its transcript
/// (7312346), one recalled (7312347) and a notice with no id; and a group.
fn sample() -> Map[String, String] {
  Map([
    (
      "ledger.kith",
      (
        #|ledger
        #|  stage  lead
        #|  stage  quoted
        #|
      ),
    ),
    (
      "members/felix.kith",
      (
        #|member felix
        #|  name   Felix
        #|  email  felix@example.com
        #|
        #|collect wechat wxid_abc123 by felix from 2026-11-01
        #|
        #|collect wechat 900@chatroom by felix from 2026-11-01
        #|
      ),
    ),
    (
      "members/lin.kith",
      (
        #|member lin
        #|  name   Lin
        #|  email  lin@example.com
        #|
      ),
    ),
    (
      "people/zhang-wei.kith",
      (
        #|person zhang-wei
        #|  name     张伟
        #|  company  acme
        #|  wechat   wxid_abc123
        #|
      ),
    ),
    (
      "people/li-na.kith",
      (
        #|person li-na
        #|  name    李娜
        #|  wechat  wxid_lina
        #|
      ),
    ),
    (
      "people/old-chen.kith",
      (
        #|person old-chen
        #|  name  老陈
        #|
      ),
    ),
    (
      "companies/acme.kith",
      (
        #|company acme
        #|  name  Acme
        #|
      ),
    ),
    (
      "deals/acme-2027.kith",
      (
        #|deal acme-2027
        #|  name     年度合同
        #|  company  acme
        #|  person   zhang-wei
        #|
      ),
    ),
    (
      "journal/2026/12/felix.kith",
      (
        #|2026-12-01 stage acme-2027 lead by felix
        #|
        #|2026-12-02 talk zhang-wei by felix
        #|  谈了年度合同，预算要等一月批
        #|  > 一月预算下来我们就签
        #|  > 报价单发我
        #|  source wechat:felix/wxid_abc123/7312345
        #|  source wechat:felix/wxid_abc123/7312346
        #|
        #|2026-12-02 promise P12ab felix -> zhang-wei due 2026-12-05
        #|  发报价单
        #|
        #|2026-12-02 promise P9 zhang-wei -> felix
        #|  介绍采购
        #|
        #|2026-12-03 reviewed wechat:felix/wxid_abc123 to 4 by felix
        #|
      ),
    ),
    (
      "journal/2026/12/lin.kith",
      (
        #|2026-12-02 promise P7 lin -> li-na due 2026-12-20
        #|  sample kit
        #|
        #|2026-12-03 stage acme-2027 quoted by lin
        #|
        #|2026-12-04 done P9
        #|
        #|2026-12-04 fact acme by lin
        #|  moved to Ningbo
        #|
      ),
    ),
    (
      "raw/wechat/felix/wxid_abc123/2026-11.jsonl",
      (
        #|{"seq":7,"line":"message","id":"7312349","at":"2026-11-30T23:00:00Z","sender":{"id":"wxid_abc123","name":"张伟"},"kind":"text","text":"合同 late"}
        #|
      ),
    ),
    (
      "raw/wechat/felix/wxid_abc123/2026-12.jsonl",
      (
        #|{"seq":1,"line":"message","id":"7312345","at":"2026-12-02T01:00:00Z","sender":{"id":"wxid_abc123","name":"张伟"},"kind":"text","text":"好的，一月预算下来我们就签合同"}
        #|{"seq":2,"line":"message","id":"7312346","at":"2026-12-02T01:01:00Z","sender":{"id":"wxid_abc123","name":"张伟"},"kind":"voice","text":"","fields":{"length_ms":2100},"files":["7312346"]}
        #|{"seq":3,"line":"file","of":"7312346","file":"7312346","sha256":"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855","size":0,"content_type":"audio/mpeg","name":"a.mp3"}
        #|{"seq":4,"line":"transcript","of":"7312346","text":"报价单发我，合同也发","by":"whisper"}
        #|{"seq":5,"line":"message","id":"7312347","at":"2026-12-02T02:00:00.5Z","sender":{"id":"wxid_felix","name":"Felix"},"kind":"text","text":"合同 ABC 发错了"}
        #|{"seq":6,"line":"recalled","of":"7312347"}
        #|{"seq":8,"line":"message","id":"x1","at":"2026-12-06T02:00:00Z","sender":null,"kind":"system","text":"notice"}
        #|
      ),
    ),
    (
      "raw/wechat/felix/900@chatroom/2026-11.jsonl",
      (
        #|{"seq":1,"line":"message","id":"88","at":"2026-11-10T02:00:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"text","text":"hello"}
        #|
      ),
    ),
  ])
}

///|
fn texts(files : Map[String, String]) -> Array[@ledger.Text] {
  let texts = files.to_array()
  texts.sort()
  texts
}

///|
/// The faults of the sample with `old` written `new` in `path`, each `code
/// file:line message -> fix`.
fn broken(
  path : String,
  old : String,
  new : String,
  pushed~ : Array[@ledger.Text] = [],
) -> String raise {
  let files = sample()
  let text = files.get_or_default(path, "")
  if text != "" {
    assert_true(text.contains(old), msg="`\{old}` is not in \{path}")
  }
  files[path] = text.replace(old~, new~)
  [
    for fault in @ledger.Ledger::read(texts(files), pushed~).faults() => {
      let at = fault.at.unwrap()
      "\{@help.Table::code(fault.code)} \{at.file}:\{at.line} \{fault.message} -> \{fault.fix}"
    }
  ].join("\n")
}

///|
let felix : String = "journal/2026/12/felix.kith"

///|
let lin : String = "journal/2026/12/lin.kith"

///|
let raw : String = "raw/wechat/felix/wxid_abc123/2026-12.jsonl"

///|
test "a ledger that keeps every rule has no fault" {
  assert_eq(broken("ledger.kith", "", ""), "")
}

///|
test "rule 1: a file reads, is laid out as fmt would, and is in its place" {
  inspect(
    broken(felix, "2026-12-02 talk", "2026-12-32 talk"),
    content=(
      #|syntax journal/2026/12/felix.kith:3 `2026-12-32` is not a day there is, `YYYY-MM-DD` -> write it as `<date> talk <person> by <member>` (`kith-and-kin help format`)
    ),
  )
  inspect(
    broken("companies/acme.kith", "name  Acme", "name Acme"),
    content=(
      #|layout companies/acme.kith:2 the file is not in the one layout -> run `kith-and-kin fmt`
    ),
  )
  inspect(
    broken(lin, "quoted by lin", "quoted by felix"),
    content=(
      #|misplaced journal/2026/12/lin.kith:4 `2026-12-03 stage acme-2027 quoted by felix` belongs in `journal/2026/12/felix.kith` -> move the record there, or correct its header
    ),
  )
  inspect(
    broken(lin, "2026-12-04 fact", "2026-11-04 fact"),
    content=(
      #|misplaced journal/2026/12/lin.kith:8 `2026-11-04 fact acme by lin` belongs in `journal/2026/11/lin.kith` -> move the record there, or correct its header
    ),
  )
  inspect(
    broken("people/Wang.kith", "", "; x\n"),
    content=(
      #|misplaced people/Wang.kith:1 the ledger keeps no file here -> move what it holds to where `kith-and-kin help format` says, then delete it
    ),
  )
}

///|
test "rule 2: who is named has a profile, and no id is held twice" {
  inspect(
    broken("people/zhang-wei.kith", "company  acme", "company  acne"),
    content=(
      #|no_profile people/zhang-wei.kith:3 no company is `acne` -> correct the id, or write the profile: `kith-and-kin company acne --name <name>`
    ),
  )
  inspect(
    broken(lin, "fact acme ", "fact acme-2027 "),
    content=(
      #|no_profile journal/2026/12/lin.kith:8 `acme-2027` is a deal, not a person or company -> correct the id, or write the profile: `kith-and-kin person acme-2027 --name <name>`
    ),
  )
  inspect(
    broken("journal/2026/12/wu.kith", "", "2026-12-05 drop P7\n"),
    content=(
      #|no_profile journal/2026/12/wu.kith:1 no member is `wu` -> correct the id, or write the profile: `kith-and-kin member wu --name <name>`
    ),
  )
  inspect(
    broken("people/zhang-wei.kith", "wxid_abc123", "wxid_lina"),
    content=(
      #|held_twice people/zhang-wei.kith:4 the wechat `wxid_lina` is held at `people/li-na.kith:3` already -> keep it in one of the two, and give the other its own
    ),
  )
  inspect(
    broken("companies/li-na.kith", "", "company li-na\n  name  Li\n"),
    content=(
      #|held_twice people/li-na.kith:1 the id `li-na` is held at `companies/li-na.kith:1` already -> keep it in one of the two, and give the other its own
    ),
  )
  inspect(
    broken("members/lin.kith", "lin@example.com", "Felix@example.com"),
    content=(
      #|held_twice members/lin.kith:3 the email `Felix@example.com` is held at `members/felix.kith:3` already -> keep it in one of the two, and give the other its own
    ),
  )
  inspect(
    broken(
      "people/li-na.kith", "wxid_lina\n", "wxid_lina\n  email   FELIX@example.com\n",
    ),
    content=(
      #|held_twice people/li-na.kith:4 the email `FELIX@example.com` is held at `members/felix.kith:3` already -> keep it in one of the two, and give the other its own
    ),
  )
  inspect(
    broken(
      "people/li-na.kith", "wxid_lina\n", "wxid_lina\n  phone   137-5719-1239\n  phone   13757191239\n",
    ),
    content=(
      #|held_twice people/li-na.kith:5 the phone `13757191239` is held at `people/li-na.kith:4` already -> keep it in one of the two, and give the other its own
    ),
  )
}

///|
test "rule 3: a source is a message, and a quotation is verbatim in one" {
  inspect(
    broken(felix, "wxid_abc123/7312346", "wxid_abc123/7312340"),
    content=(
      #|no_source journal/2026/12/felix.kith:8 no message of the raw files is `wechat:felix/wxid_abc123/7312340` -> name the message by the `source` that `kith-and-kin search <its words>` answers
    ),
  )
  // One character: 签 for 鉴.
  inspect(
    broken(
      felix, "一月预算下来我们就签", "一月预算下来我们就鉴",
    ),
    content=(
      #|not_verbatim journal/2026/12/felix.kith:5 `一月预算下来我们就鉴` is not in the words of a source of this record -> copy the words from the message as they are, or say it in your own, without `>`
    ),
  )
  inspect(
    broken(lin, "  moved to Ningbo", "  moved\n  > to Ningbo"),
    content=(
      #|no_source journal/2026/12/lin.kith:10 a quotation in a record with no source -> add the `source` it is quoted from, or say it in your own words, without `>`
    ),
  )
  inspect(
    broken(felix, "to 4 by", "to 9 by"),
    content=(
      #|no_source journal/2026/12/felix.kith:16 `wechat:felix/wxid_abc123` has 8 lines, and this says it was read to 9 -> name the `seq` of the last line that was read
    ),
  )
}

///|
test "rule 4: a promise is settled once, while open, not before its day" {
  inspect(
    broken(lin, "done P9", "done P8"),
    content=(
      #|not_open journal/2026/12/lin.kith:6 no promise is `P8` -> settle a promise that `kith-and-kin promises` answers, on its day or later, or delete the record
    ),
  )
  inspect(
    broken(lin, "2026-12-04 done P9", "2026-12-01 done P9"),
    content=(
      #|not_open journal/2026/12/lin.kith:6 `P9` was made on 2026-12-02, after this -> settle a promise that `kith-and-kin promises` answers, on its day or later, or delete the record
    ),
  )
  // The later of the two is the one at fault, whichever file is read first.
  inspect(
    broken(
      felix, "2026-12-03 reviewed", "2026-12-05 drop P9\n\n2026-12-03 reviewed",
    ),
    content=(
      #|not_open journal/2026/12/felix.kith:16 `P9` was settled already, at `journal/2026/12/lin.kith:6` -> settle a promise that `kith-and-kin promises` answers, on its day or later, or delete the record
    ),
  )
}

///|
test "rule 5: a stage is one ledger.kith lists" {
  inspect(
    broken(lin, "quoted by", "won by"),
    content=(
      #|no_stage journal/2026/12/lin.kith:4 `won` is no stage of `ledger.kith` -> use one it lists (`lead`, `quoted`), or add `stage won` to it
    ),
  )
}

///|
test "rule 6: a raw file only grew, its lines whole and in order, its chat collected" {
  // A line edited after it was pushed.
  inspect(
    broken(raw, "ABC 发错了", "发错了", pushed=[(raw, sample()[raw])]),
    content=(
      #|raw_changed raw/wechat/felix/wxid_abc123/2026-12.jsonl:5 this line was pushed and is changed or gone: a raw file only grows -> put the line back as `git show @{upstream}:raw/wechat/felix/wxid_abc123/2026-12.jsonl` has it
    ),
  )
  let shorter = sample()[raw].split_at(
      sample()[raw].find("{\"seq\":6").unwrap(),
    ).0
  assert_eq(
    broken("ledger.kith", "", "", pushed=[(raw, shorter.to_owned())]),
    "",
  )
  inspect(
    broken(raw, "{\"seq\":8,", "{\"seq\":9,"),
    content=(
      #|raw_seq raw/wechat/felix/wxid_abc123/2026-12.jsonl:7 `seq` 9 follows 7: the lines between are missing -> put the file back as `git log -p -- <file>` shows it was: only the tool writes raw files
    ),
  )
  inspect(
    broken(raw, "{\"seq\":8,", "{\"seq\":7,"),
    content=(
      #|raw_seq raw/wechat/felix/wxid_abc123/2026-12.jsonl:7 `seq` 7 is there twice -> put the file back as `git log -p -- <file>` shows it was: only the tool writes raw files
    ),
  )
  inspect(
    broken(raw, "{\"seq\":8,", "{\"seq\":5,"),
    content=(
      #|raw_seq raw/wechat/felix/wxid_abc123/2026-12.jsonl:7 `seq` 5 comes after 6 -> put the file back as `git log -p -- <file>` shows it was: only the tool writes raw files
    ),
  )
  inspect(
    broken(
      "members/felix.kith", "\ncollect wechat wxid_abc123 by felix from 2026-11-01\n",
      "",
    ),
    content=(
      #|not_collected raw/wechat/felix/wxid_abc123/2026-11.jsonl:1 `wechat:felix/wxid_abc123` has raw files and no `collect` -> `felix` registers it, `kith-and-kin collect wechat wxid_abc123 --from <date>`, or delete the files before they are synced
    ),
  )
  inspect(
    broken(
      "members/lin.kith", "lin@example.com\n", "lin@example.com\n\ncollect wechat 900@chatroom by lin from 2026-12-01\n",
    ),
    content=(
      #|group_twice members/lin.kith:5 the group `900@chatroom` is collected at `members/felix.kith:7` already -> keep the `collect` of one of the two members
    ),
  )
}

///|
test "two members may collect a chat with the same person" {
  assert_eq(
    broken(
      "members/lin.kith", "lin@example.com\n", "lin@example.com\n\ncollect wechat wxid_abc123 by lin from 2026-12-01\n",
    ),
    "",
  )
}

///|
test "a raw line that is not the tool's is named with why" {
  let cases = [
    ("{\"seq\":8,", "{\"seq\":8,,", "it is not JSON"),
    ("{\"seq\":8,", "{\"seq\":0,", "`seq` is not a whole number from 1"),
    ("\"line\":\"recalled\"", "\"line\":\"lost\"", "`line` is none of"),
    ("\"size\":0", "\"size\":0.5", "`size` is not a whole number of bytes"),
    ("e3b0", "E3B0", "`sha256` is not 64 hexadecimal digits"),
    ("\"recalled\",", "\"recalled\",\"x\":1,", "the line has no `x`"),
    ("T02:00:00.5Z", "T25:00:00Z", "`at` is not a time in UTC"),
    ("T02:00:00.5Z", "T10:00:00+08:00", "`at` is not a time in UTC"),
    (
      "2026-12-06T", "2026-11-06T", "a message of 2026-11 in the file of 2026-12",
    ),
    (
      "\"recalled\",\"of\":\"7312347\"", "\"recalled\",\"of\":\"1\"", "which no line before it holds",
    ),
    (
      "\"recalled\",\"of\":\"7312347\"", "\"recalled\",\"of\":\"7312349\"", "which no line before it holds",
    ),
    (
      "\"line\":\"message\",\"id\":\"x1\",\"at\":\"2026-12-06T02:00:00Z\",\"sender\":null,\"kind\":\"system\",\"text\":\"notice\"",
      "\"line\":\"recalled\",\"of\":\"7312349\"", "a message of 2026-11, and belongs in that month's file",
    ),
    (
      "\"text\":\"notice\"}\n", "\"text\":\"notice\"}", "ends in the middle of a line",
    ),
  ]
  for one in cases {
    let (old, new, why) = one
    let found = broken(raw, old, new)
    assert_true(
      found.has_prefix("raw_line \{raw}:") &&
      found.contains(why) &&
      !found.contains("\n"),
      msg="\{new}: \{found}",
    )
  }
}

///|
fn day(text : String) -> @kith.Date {
  @kith.Date::parse(text).unwrap()
}

///|
/// The moment `text` writes, in Shanghai; a day, as it begins there.
fn moment(text : String) -> @kith.Now {
  let text = if text.contains("T") { text } else { "\{text}T00:00+08:00" }
  @kith.Now::at(@kith.instant(text).unwrap().1, zone=8 * 3600)
}

///|
fn ledger() -> @ledger.Ledger {
  @ledger.Ledger::read(texts(sample()))
}

///|
test "promises answers the open ones, the soonest due first" {
  let ids = (answer : @core.Answer) => {
    guard answer is Promises(promises) else { ["not promises"] }
    [
      for one in promises => "\{one.promise} \{one.overdue}"
    ]
  }
  let on = moment("2026-12-06")
  let all = ledger().promises(on, overdue=false, by=None)
  assert_eq(ids(all), ["P12ab true", "P7 false"])
  assert_eq(ids(ledger().promises(on, overdue=true, by=None)), ["P12ab true"])
  // Due today is not overdue.
  let due = moment("2026-12-05")
  assert_eq(ids(ledger().promises(due, overdue=true, by=None)), [])
  // A time of that day comes first, and is past once it is.
  let files = sample()
  files[lin] = files[lin].replace(
    old="due 2026-12-20",
    new="due 2026-12-05T14:00+08:00",
  )
  let timed = at => {
    ids(
      @ledger.Ledger::read(texts(files)).promises(
        moment(at),
        overdue=false,
        by=None,
      ),
    )
  }
  assert_eq(timed("2026-12-05T14:00+08:00"), ["P7 false", "P12ab false"])
  assert_eq(timed("2026-12-05T14:01+08:00"), ["P7 true", "P12ab false"])
  let lins = ledger().promises(on, overdue=false, by=Some("lin"))
  assert_eq(ids(lins), ["P7 false"])
  assert_true(
    ledger().promises(on, overdue=false, by=Some("li-na"))
    is Refused(faults=[{ code: Unknown, .. }], ..),
  )
}

///|
test "quiet reads talks and raw messages, a notice being no contact" {
  let people = (on, days) => {
    guard ledger().quiet(day(on), days) is Quiet(quiet) else { ["not quiet"] }
    [
      for one in quiet => {
        "\{one.person} \{one.last_contact.value.unwrap_or("never")} \{one.days.value.unwrap_or(-1)}"
      }
    ]
  }
  assert_eq(people("2026-12-12", 10), [
    "old-chen never -1", "li-na 2026-11-10 32", "zhang-wei 2026-12-02 10",
  ])
  assert_eq(people("2026-12-12", 11), [
    "old-chen never -1", "li-na 2026-11-10 32",
  ])
}

///|
test "show computes a deal's stage, promises, last contact and records" {
  let shown = (id, limit) => {
    guard ledger().show(moment("2026-12-06"), id, limit) is Shown(shown) else {
      fail("nothing of \{id}")
    }
    shown
  }
  let deal = shown("acme-2027", 3)
  assert_eq(deal.stage.value, Some("quoted"))
  assert_eq(deal.last_contact.value, Some("2026-12-02"))
  assert_eq([ for one in deal.promises => one.promise ], ["P12ab"])
  assert_eq([ for one in deal.records => "\{one.file}:\{one.line}" ], [
    "\{lin}:8",
    "\{lin}:6",
    "\{lin}:4",
  ])
  assert_eq(deal.chats, [
    { chat: "wechat:felix/wxid_abc123", seq: 8, reviewed: 4, },
  ])
  // A company is its people and its deals too.
  let company = shown("acme", 50)
  assert_eq((company.kind, company.stage.value), ("company", None))
  assert_eq(company.records.length(), 7)
  let person = shown("zhang-wei", 1)
  assert_eq(person.fields[0], { field: "name", value: "张伟", })
  assert_eq(person.records[0].record, "2026-12-04 done P9\n")
  assert_true(
    ledger().show(moment("2026-12-06"), "lin", 1)
    is Refused(faults=[{ code: Unknown, .. }], ..),
  )
}

///|
test "search finds the late, the transcribed and the recalled, newest first" {
  guard ledger().search("合同", 10) is Found(records~, messages~, total~, ..) else {
    fail("nothing")
  }
  assert_eq([ for one in records => "\{one.file}:\{one.line}" ], ["\{felix}:3"])
  assert_eq(
    [
      for one in messages => "\{one.seq} \{one.source} \{one.recalled}"
    ],
    [
      "5 wechat:felix/wxid_abc123/7312347 true", "2 wechat:felix/wxid_abc123/7312346 false",
      "1 wechat:felix/wxid_abc123/7312345 false", "7 wechat:felix/wxid_abc123/7312349 false",
    ],
  )
  assert_eq(total, 5)
  guard ledger().search("abc", 1) is Found(messages~, total=1, ..) else {
    fail("case matters")
  }
  assert_true(messages[0].recalled)
}

///|
test "a file goes into git up to the limit, itself included" {
  assert_eq(ledger().git_limit(), 50L)
  assert_true(@ledger.fits_git(52428800L, 50L))
  assert_true(!@ledger.fits_git(52428801L, 50L))
}
