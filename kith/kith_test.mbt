///|
/// The sample of every kind of record, as it is laid out.
let sample : String =
  #|; our ledger
  #|
  #|ledger
  #|  stage      lead
  #|  stage      谈判
  #|  ; tens of photos a day
  #|  git-limit  50 MiB
  #|
  #|store
  #|  endpoint  https://s3.example.com
  #|  region    cn-north-1
  #|  bucket    kith
  #|  prefix    team/
  #|
  #|member felix
  #|  name   Felix
  #|  email  felix@example.com
  #|
  #|; met at the fair
  #|person zhang-wei
  #|  name     张伟
  #|  company  acme
  #|  wechat   wxid_abc123
  #|
  #|company acme
  #|  name  Acme
  #|
  #|deal acme-2027
  #|  name     年度合同
  #|  company  acme
  #|  person   zhang-wei
  #|
  #|collect wechat wxid_abc123 by felix from 2026-12-01
  #|
  #|collect wechat 123@chatroom by felix from 2026-12-01 until 2026-12-31
  #|
  #|2026-12-09 talk zhang-wei by felix
  #|  谈了年度合同，预算要等一月批
  #|  \
  #|  \source of the delay: the bank
  #|  > 一月预算下来我们就签
  #|  source wechat:felix/wxid_abc123/7312345
  #|
  #|2026-12-09 fact acme by felix
  #|  moved to Ningbo
  #|
  #|2026-12-09 promise P12ab felix -> zhang-wei due 2026-12-15
  #|  发报价单
  #|
  #|2026-12-14 done P12ab
  #|
  #|2026-12-14 drop P9
  #|
  #|2026-12-14 stage acme-2027 谈判 by felix
  #|
  #|2026-12-14 reviewed wechat:felix/wxid_abc123 to 41 by felix
  #|

///|
fn blocks(text : String) -> FixedArray[@kith.Block] raise {
  let file = @kith.File::parse(text)
  assert_eq(file.flaws, [])
  file.blocks
}

///|
test "every kind of record reads, and prints as it is laid out" {
  assert_eq(@kith.print(blocks(sample)), sample)
  let kinds = [
    for block in blocks(sample) if block.record is Some(record) => {
      record.head.kind().word()
    }
  ]
  for kind in @kith.Kind::all() {
    assert_true(kinds.contains(kind.word()), msg=kind.word())
  }
}

///|
test "a file laid out by hand prints in the one layout, its comments kept" {
  let text =
    #|;a
    #|
    #|
    #|person   li-na
    #|	name 李娜  
    #|; b
    #|    company	acme
    #|company acme
    #|  name Acme  Ltd
    #|
    #|  ; c
  let laid =
    #|;a
    #|
    #|person li-na
    #|  name     李娜
    #|  ; b
    #|  company  acme
    #|
    #|company acme
    #|  name  Acme  Ltd
    #|
    #|; c
    #|
  assert_eq(@kith.print(blocks(text)), laid)
}

///|
/// The flaws of `text`, each `line: message -> fix`.
fn flaws(text : String) -> Array[String] {
  [
    for flaw in @kith.File::parse(text).flaws => {
      "\{flaw.line}: \{flaw.message} -> \{flaw.fix}"
    }
  ]
}

///|
test "every flaw of a file is named at once, with its line and fix" {
  let text =
    #|person Zhang
    #|  name x
    #|
    #|person li-na
    #|  phone 1
    #|  company Acme Ltd
    #|  company acme
    #|
    #|  stray
    #|
    #|2026-02-29 talk li-na by felix
    #|
    #|2026-12-09 talk li-na by felix
    #|  >
    #|  source code
    #|
    #|2026-12-09 fact li-na by felix
    #|  > only her words
    #|
    #|hello
  let found = flaws(text)
  inspect(
    found.join("\n"),
    content=(
      #|1: `Zhang` is not an id: lowercase letters, digits and `-`, starting with a letter or digit -> write it as `person <id>`
      #|5: a `person` has no field `phone` -> use one of its fields, `name`, `company`, `wechat`, or make the line a comment with `;`
      #|6: `company` is `Acme Ltd` -> give it an id: lowercase letters, digits and `-`, starting with a letter or digit
      #|7: `company` is given twice -> keep one of them
      #|4: the `person` has no `name` -> add the field `name`: The name people say.
      #|9: an indented line with no record above it -> put it under its record's header with no blank line between: a blank line ends a record, and one of its text is written `\`
      #|11: `2026-02-29` is not a day there is, `YYYY-MM-DD` -> write it as `<date> talk <person> by <member>`
      #|14: a quotation with no words -> quote the message's own words after `>`, or delete the line
      #|15: `code` names no message -> write it as `source <channel>:<member>/<chat>/<message id>`; for a line of text that begins with `source`, write `\` before it
      #|17: the `fact` says nothing -> write what it came to under its header, in a line of text
      #|20: `hello` is no record's header -> start a record with one of `ledger`, `store`, `member`, `person`, `company`, `deal`, `collect`, `talk`, `fact`, `promise`, `done`, `drop`, `stage`, `reviewed`, those of the journal after their date; indent the lines of a record
    ),
  )
}

///|
test "a member's email is one word with an `@`" {
  for email in ["felix", "felix @example.com"] {
    assert_eq(flaws("member felix\n  name Felix\n  email \{email}"), [
      "3: `email` is `\{email}` -> give it an email address",
    ])
  }
}

///|
test "a store's address holds no credential, and there is no field for one" {
  assert_eq(
    flaws(
      "store\n  endpoint https://key:secret@s3.example.com\n  region r\n  bucket b\n  secret s",
    ).length(),
    2,
  )
}

///|
test "a header that ends before it starts does not read" {
  assert_eq(
    flaws("collect wechat wx by felix from 2026-12-02 until 2026-12-01").length(),
    1,
  )
  assert_eq(
    flaws("2026-12-02 promise P1 a -> b due 2026-12-01\n  x").length(),
    1,
  )
}

///|
test "a day is one the calendar has, and days are counted across years" {
  let day = text => @kith.Date::parse(text).unwrap()
  for text in ["2026-13-01", "2026-04-31", "1900-02-29", "26-1-1", "0000-01-01"] {
    assert_true(@kith.Date::parse(text) is None, msg=text)
  }
  assert_eq(day("2000-03-01").since(day("2000-02-28")), 2)
  assert_eq(day("2027-01-01").since(day("2026-12-09")), 23)
  assert_eq(day("2026-12-09").since(day("1970-01-01")), 20796)
  assert_eq(day("2026-12-09").since(day("2026-12-10")), -1)
  assert_eq(day("2027-12-31").plus(60), day("2028-02-29"))
  assert_eq(day("2028-02-29").plus(-60), day("2027-12-31"))
  assert_eq(day("0001-01-02").plus(-7), day("0001-01-01"))
  assert_eq(day("9999-12-30").plus(7), day("9999-12-31"))
}

///|
/// Blocks of any records, their words drawn from the pieces that could read
/// as syntax as often as from any text.
struct Any(Array[@kith.Block])

///|
impl Debug for Any with fn to_repr(self) {
  Debug::to_repr(self.0)
}

///|
impl @quickcheck.Shrink for Any with fn shrink(self) {
  @quickcheck.Shrink::shrink(self.0.length())
  .filter(n => n >= 0 && n < self.0.length())
  .map(n => Any(self.0[:n].to_owned()))
}

///|
fn pick(choices : Array[String], state : @splitmix.RandomState) -> String {
  choices[state.next_positive_int() % choices.length()]
}

///|
fn words(size : Int32, state : @splitmix.RandomState) -> String {
  let pieces = [
    ";", "\\", ">", "source", "source ", " ", "\t", "\r", "\n", "\n\n", "　", "->",
    "by", "person x", "2026-12-09", "张伟", "name", "😀", "",
  ]
  let out = StringBuilder()
  for _ in 0..<(state.next_positive_int() % 6) {
    out.write_string(
      if state.next_positive_int() % 4 == 0 {
        @quickcheck.Arbitrary::arbitrary(size, state)
      } else {
        pick(pieces, state)
      },
    )
  }
  out.to_string()
}

///|
fn any_record(size : Int32, state : @splitmix.RandomState) -> @kith.Record {
  let one = choices => pick(choices, state)
  let id = () => one(["a", "felix", "zhang-wei", "0", "by", "source"])
  let day = () => one(["2026-12-09", "2024-02-29", "0001-01-01", "9999-12-31"])
  let promise_id = () => one(["P1", "P12ab"])
  let chat = () => one(["wechat:a/wx_1", "wechat:b/1@chatroom"])
  let heads = [
    ["ledger"],
    ["store"],
    ["member", id()],
    ["person", id()],
    ["company", id()],
    ["deal", id()],
    ["collect", "wechat", "wx_1", "by", id(), "from", day()],
    [
      "collect",
      "wechat",
      "wx_1",
      "by",
      id(),
      "from",
      "0001-01-01",
      "until",
      day(),
    ],
    [day(), "talk", id(), "by", id()],
    [day(), "fact", id(), "by", id()],
    [day(), "promise", promise_id(), id(), "->", id()],
    ["0001-01-01", "promise", promise_id(), id(), "->", id(), "due", day()],
    [day(), "done", promise_id()],
    [day(), "drop", promise_id()],
    [day(), "stage", id(), one(["谈判", "by", ";", ">"]), "by", id()],
    [day(), "reviewed", chat(), "to", one(["1", "999999999"]), "by", id()],
  ]
  let head = @kith.Head::read(heads[state.next_positive_int() % heads.length()]).unwrap()
  let kind = head.kind()
  let lines = []
  for field in kind.fields() {
    let values = match field.name {
      "name" => ["张伟", "; x", "> y", "\\", "source a", "a  b"]
      "email" => ["a@b"]
      "git-limit" => ["1 MiB"]
      "endpoint" => ["https://x"]
      _ => ["a", "wx1"]
    }
    if field.required || state.next_positive_int() % 2 == 0 {
      lines.push(@kith.Line::field(field.name, one(values)))
    }
    if field.many {
      lines.push(@kith.Line::field(field.name, one(values)))
    }
  }
  if kind.fields().is_empty() && !(kind is Collect) {
    lines.push_iter(@kith.Line::text("x" + words(size, state)).iter())
    for _ in 0..<(state.next_positive_int() % 4) {
      lines.push_iter(@kith.Line::text(words(size, state)).iter())
      if @kith.Line::quote(words(size, state)) is Ok(line) {
        lines.push(line)
      }
      lines.push(@kith.Line::source("\{chat()}/7312345").unwrap())
    }
  }
  if state.next_positive_int() % 2 == 0 {
    lines.insert(
      state.next_positive_int() % (lines.length() + 1),
      @kith.Line::comment(words(size, state)),
    )
  }
  @kith.Record::new(head, lines).unwrap()
}

///|
impl @quickcheck.Arbitrary for Any with fn arbitrary(size, state) {
  Any(
    [
      for _ in 0..<(state.next_positive_int() % 5) => {
        let comments = [
          for _ in 0..<(state.next_positive_int() % 3) => words(size, state)
        ]
        @kith.Block::new(comments, any_record(size, state))
      }
    ],
  )
}

///|
test "printing any records and parsing them gives the same records" {
  @quickcheck.check(
    (any : Any) => {
      let file = @kith.File::parse(@kith.print(any.0))
      file.flaws.is_empty() && file.blocks == FixedArray::from_array(any.0)
    },
    count=2000,
  )
}
