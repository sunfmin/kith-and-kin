///|
/// The sample whose configuration declares fields, and where lin's journal
/// ends in `more`.
fn declaring(more : String) -> Map[String, String] {
  let files = sample()
  files["ledger.kith"] = files["ledger.kith"] +
    (
      #|
      #|field person 来源
      #|  purpose  How they heard of us.
      #|  value    朋友 介绍
      #|  value    other
      #|  quoted   yes
      #|
      #|field person likes
      #|  purpose  What to bring.
      #|  many     yes
      #|
      #|field person city
      #|  purpose  Where they are.
      #|
      #|field deal size
      #|  purpose  How large it is.
      #|  value    small
      #|  value    large
      #|
    )
  files[lin] = files[lin] + more
  files
}

///|
/// The faults of the sample where lin's journal ends in `more`, each `code line
/// message -> fix`.
fn faults(more : String) -> String {
  [
    for fault in @ledger.Ledger::read(texts(declaring(more))).faults() => {
      "\{@help.Table::code(fault.code)} \{fault.at.unwrap().line} \{fault.message} -> \{fault.fix}"
    }
  ].join("\n")
}

///|
/// A chat's message, to quote.
let quoted : String = "  > 一月预算下来我们就签\n  source wechat:felix/wxid_abc123/7312345\n"

///|
test "rule 5: a set names a field declared of its kind, with values it may take" {
  assert_eq(
    faults(
      "\n2026-12-05 set zhang-wei 来源 by lin\n  = 朋友 介绍\n\{quoted}\n2026-12-05 set zhang-wei likes by lin\n  = tea\n  = boats\n",
    ),
    "",
  )
  inspect(
    faults(
      (
        #|
        #|2026-12-05 set zhang-wei size by lin
        #|  = large
        #|
        #|2026-12-05 set acme size by lin
        #|  = large
        #|
        #|2026-12-05 set acme-2027 size by lin
        #|  ; a guess
        #|  = huge
        #|
        #|2026-12-05 set zhang-wei city by lin
        #|  = Ningbo
        #|  = Suzhou
        #|
        #|2026-12-05 set zhang-wei 来源 by lin
        #|  = other
        #|
        #|2026-12-05 set nobody city by lin
        #|  = Ningbo
        #|
      ),
    ),
    content=(
      #|no_field 11 `ledger.kith` declares no field `size` of a person -> use one it does (`来源`, `likes`, `city`), or add a record `field person size` to it (`kith-and-kin help format`)
      #|no_field 14 `ledger.kith` declares no field `size` of a company -> add a record `field company size` to it (`kith-and-kin help format`)
      #|not_allowed 19 `huge` is no value of `size` -> use one `ledger.kith` allows (`small`, `large`), or add `value huge` to the field there
      #|not_allowed 21 `city` takes one value, and this gives several -> keep one, or add `many yes` to the field in `ledger.kith`
      #|unquoted 25 `来源` needs a quotation, and this has none -> quote the words that gave the value, `--quote <words>`, and name their message, `--source <message>`
      #|no_profile 28 no person or company or deal is `nobody` -> correct the id, or write the profile: `kith-and-kin person nobody --name <name>`
    ),
  )
  // Its quotation is held to its source as any other.
  assert_true(
    faults(
      "\n2026-12-05 set zhang-wei 来源 by lin\n  = other\n\{quoted.replace(old="一月", new="二月")}",
    ).has_prefix("not_verbatim "),
  )
  let twice = declaring("")
  twice["ledger.kith"] = twice["ledger.kith"] +
    "\nfield deal city\n  purpose  x\n\nfield person city\n  purpose  x\n"
  assert_true(
    @ledger.Ledger::read(texts(twice)).faults() is [{ code: HeldTwice, .. }],
  )
}

///|
test "show gives each field's last value, and those missing in the order declared" {
  let shown = more => {
    guard @ledger.Ledger::read(texts(declaring(more))).show(
        moment("2026-12-06"),
        "zhang-wei",
        1,
      )
      is Shown(shown) else {
      fail("nothing")
    }
    (
      [
        for one in shown.known => {
          "\{one.field} \{[..one.values].join("+")} \{one.date}"
        }
      ],
      [
        for one in shown.missing => one.field
      ],
      shown.records[0].record,
    )
  }
  let (known, missing, _) = shown("")
  assert_eq((known, missing), ([], ["来源", "likes", "city"]))
  let (known, missing, record) = shown(
    "\n2026-12-05 set zhang-wei city by lin\n  = Ningbo\n\n2026-12-05 set zhang-wei likes by lin\n  = tea\n  = boats\n\n2026-12-05 set zhang-wei city by lin\n  = Suzhou\n\n2026-12-04 set zhang-wei city by lin\n  = Wuxi\n",
  )
  assert_eq(known, ["likes tea+boats 2026-12-05", "city Suzhou 2026-12-05"])
  assert_eq(missing, ["来源"])
  assert_eq(record, "2026-12-05 set zhang-wei city by lin\n  = Suzhou\n")
}

///|
test "list gives who is at a stage and has a value, and the day of each stage" {
  let ledger = @ledger.Ledger::read(
    texts(
      declaring(
        "\n2026-12-05 stage acme-2027 lead by lin\n\n2026-12-05 set acme-2027 size by lin\n  = large\n",
      ),
    ),
  )
  let list = (kind, stage, fields : Array[(String, String)]) => {
    let fields = FixedArray::from_iter(
      fields
      .iter()
      .map(one => {
        let given : @core.Given = { field: one.0, value: one.1, }
        given
      }),
    )
    match ledger.list(kind, stage, fields) {
      Listed(found) =>
        [
          for one in found => {
            let deals = [
              for deal in one.deals => {
                let reached = [
                  for at in deal.reached => "\{at.stage} \{at.date}"
                ]
                "\{deal.deal} \{deal.stage.value.unwrap_or("-")} (\{reached.join(", ")})"
              }
            ]
            "\{one.id} [\{deals.join("; ")}]"
          }
        ]
      Refused(faults~, ..) =>
        ["\{@help.Table::code(faults[0].code)} \{faults[0].message}"]
      _ => []
    }
  }
  // Back at its first stage, it keeps the day it reached each first.
  let deal = "acme-2027 lead (lead 2026-12-01, quoted 2026-12-03)"
  assert_eq(list("deal", None, []), ["acme-2027 [\{deal}]"])
  assert_eq(list("deal", Some("quoted"), []), [])
  assert_eq(list("deal", Some("lead"), [("size", "large")]), [
    "acme-2027 [\{deal}]",
  ])
  assert_eq(list("deal", None, [("size", "small")]), [])
  assert_eq(list("person", None, []), [
    "li-na []",
    "old-chen []",
    "zhang-wei [\{deal}]",
  ])
  assert_eq(list("person", Some("lead"), []), ["zhang-wei [\{deal}]"])
  assert_eq(list("company", Some("lead"), []), ["acme [\{deal}]"])
  assert_eq(list("deal", Some("won"), []), [
    "unknown `ledger.kith` has no stage `won`",
  ])
  assert_eq(list("person", None, [("size", "large")]), [
    "unknown `ledger.kith` has no field of a person `size`",
  ])
  assert_eq(list("deal", None, [("size", "huge")]), [
    "unknown `ledger.kith` has no value of `size` `huge`",
  ])
}

///|
test "a value or a stage set back on the same day is written again" {
  let files = declaring("")
  let write = (kind, words) => {
    let draft : @core.Draft = Journal(kind~, words~, said=said(""))
    guard write(draft, files~) is Ok(written) else { fail("refused") }
    files[written.path] = written.after
    written.before != Some(written.after)
  }
  for
    one in [
      ("set", ["zhang-wei", "city", "Ningbo"], ["zhang-wei", "city", "Wuxi"]),
      ("stage", ["acme-2027", "lead"], ["acme-2027", "quoted"]),
    ] {
    let (kind, a, b) = one
    let changed = [a, a, b, b, a, a].map(words => {
      write(kind, FixedArray::from_array(words))
    })
    assert_eq(changed, [true, false, true, false, true, false])
  }
}
