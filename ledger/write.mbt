///|
/// What a write leaves of one file: its path, its text before, none when it
/// was not there, and after, and the record written, or found there already.
pub struct Written {
  path : String
  before : String?
  after : String
  record : String
}

///|
/// Why a command that needs a member to run it was refused.
pub let no_member : @core.Fault = {
  code: NoMember,
  message: "the git email of this repository is no member's",
  fix: "run `\{@core.binary} member <id> --name <name>`, or set the email a member has: `git config user.email <email>`",
  at: None,
}

///|
/// The chats whose raw files the rules need to judge `draft`: those its
/// sources and its header name.
pub fn chats(draft : @core.Draft) -> Array[@kith.Chat] {
  match draft {
    Journal(words~, said~, ..) =>
      [
        ..said.source
        .iter()
        .filter_map(text => @kith.Source::parse(text).map(source => source.chat)),
        ..words.iter().filter_map(word => @kith.Chat::parse(word)),
      ]
    _ => []
  }
}

///|
/// What writing `draft` leaves of the ledger of `files`, run on the day `today`
/// by whoever git calls `email`; or every fault it would add.
pub fn write(
  files : Array[Text],
  draft : @core.Draft,
  email~ : String?,
  today~ : @kith.Date,
) -> Result[Written, Array[@core.Fault]] {
  let ledger = Ledger::read(files)
  let who = email.bind(email => ledger.who(email))
  guard who is Some(_) || draft is Profile(..) else { return Err([no_member]) }
  let who = who.unwrap_or(nobody)
  if draft is Collect(by={ value: Some(by), }, ..) && by != "\{who}" {
    return Err([
      {
        code: NotYours,
        message: "`\{by}` is not the member running this, `\{who}`",
        fix: "`\{by}` runs `\{@core.binary} collect` in their own clone: only they can agree to share their chat",
        at: None,
      },
    ])
  }
  let read = words => @kith.Head::read(words).map_err(flaw => [syntax(flaw)])
  match draft {
    Profile(kind~, id~, fields~) =>
      read([kind, id]).bind(head => {
        let is_new = !ledger.entries.any(entry => entry.record.head == head)
        // A new member is whoever runs this, unless they say otherwise.
        let fields = if is_new &&
          head is Member(_) &&
          email is Some(email) &&
          !fields.any(given => given.field == "email") {
          FixedArray::from_array([..fields, { field: "email", value: email, }])
        } else {
          fields
        }
        ledger.put(files, head, who, held => held.head == head, held => {
          set(held.map_or([], held => [..held.lines]), fields)
        })
      })
    Collect(channel~, chat~, from~, until~, ..) =>
      read(
        [
          "collect",
          channel,
          chat,
          "by",
          "\{who}",
          "from",
          from,
          ..until.value.map_or([], day => ["until", day]),
        ],
      ).bind(head => {
        ledger.put(
          files,
          head,
          who,
          // In the place of the record that set the chat aside, too.
          held => {
            held.head is (Collect(chat=held, ..) | Aside(chat=held, ..)) &&
            head is Collect(chat~, ..) &&
            held == chat
          },
          held => held.map_or([], held => [..held.lines]),
        )
      })
    Aside(channel~, chat~, until~) =>
      read(
        [
          "aside",
          channel,
          chat,
          "by",
          "\{who}",
          ..until.value.map_or([], day => ["until", day]),
        ],
      ).bind(head => {
        ledger.put(
          files,
          head,
          who,
          held => {
            held.head is Aside(chat=held, ..) &&
            head is Aside(chat~, ..) &&
            held == chat
          },
          held => held.map_or([], held => [..held.lines]),
        )
      })
    Journal(kind~, words~, said~) => {
      let lines = []
      let faults = []
      let (words, values) = match (kind, [..words]) {
        ("set", [about, field, .. values]) => ([about, field], [..values])
        (_, words) => (words, [])
      }
      for
        read in [
          ..values.iter().map(text => @kith.Line::value(text)),
          ..@kith.Line::text(said.text).iter().map(line => Ok(line)),
          ..said.quote.iter().map(words => @kith.Line::quote(words)),
          ..said.source.iter().map(text => @kith.Line::source(text)),
        ] {
        match read {
          Ok(line) => lines.push(line)
          Err(flaw) => faults.push(syntax(flaw))
        }
      }
      guard faults.is_empty() else { return Err(faults) }
      let on = said.date.value.unwrap_or("\{today}")
      let put = words => {
        read(words).bind(head => {
          ledger.put(
            files,
            head,
            who,
            held => held.head == head && held.said().lines == lines_of(lines),
            held => held.map_or(lines, held => [..held.lines]),
          )
        })
      }
      match (kind, words) {
        ("promise", [from, to, .. due]) => {
          let rest = [
            from,
            "->",
            to,
            ..due.iter().flat_map(day => ["due", day].iter()),
          ]
          let seed = [on, "\{who}", ..rest, said.text].join("\n")
          put([on, kind, ledger.promise_id(seed, on, rest, lines), ..rest])
        }
        ("reviewed", [chat, seq]) =>
          put([on, kind, chat, "to", seq, "by", "\{who}"])
        ("done" | "drop", words) => put([on, kind, ..words])
        (_, words) => put([on, kind, ..words, "by", "\{who}"])
      }
    }
  }
}

///|
fn lines_of(lines : Array[@kith.Line]) -> FixedArray[@kith.Line] {
  FixedArray::from_array(lines)
}

///|
/// 13 lowercase letters and digits made from `seed`, the same every time.
pub fn digest(seed : String) -> String {
  // FNV-1a, 64 bits.
  let mut hash = 0xcbf29ce484222325UL
  for byte in @utf8.encode(seed) {
    hash = (hash ^ byte.to_uint64()) * 0x100000001b3UL
  }
  hash.to_string(radix=36).pad_start(13, '0').rev()
}

///|
/// The id of the promise `seed` says all of: made from it, so the same
/// promise written again has the same id and two members' never meet, and
/// longer where another promise holds the short one.
fn Ledger::promise_id(
  self : Ledger,
  seed : String,
  on : String,
  rest : Array[String],
  lines : Array[@kith.Line],
) -> String {
  let digits = digest(seed)
  let (made, _) = self.settle()
  for length in 5..<13 {
    let id = "P\{digits[:length]}"
    match @kith.PromiseId::parse(id).bind(id => made.get(id)) {
      Some(held) if held.record.said().lines != lines_of(lines) ||
        "\{held.record.head}" != [on, "promise", id, ..rest].join(" ") =>
        continue
      _ => return id
    }
  }
  "P\{digits}"
}

///|
/// `lines` with each field of `given` holding the values given it, in the
/// place it had, or at the end; an empty value takes the field away.
fn set(
  lines : Array[@kith.Line],
  given : FixedArray[@core.Given],
) -> Array[@kith.Line] {
  let out = lines.copy()
  let names : Array[String] = []
  for one in given {
    if !names.contains(one.field) {
      names.push(one.field)
    }
  }
  for name in names {
    let is_it = (line : @kith.Line) => line is Field(field, _) && field == name
    let place = out.search_by(is_it).unwrap_or(out.length())
    out.retain(line => !is_it(line))
    let values = [
      for one in given if one.field == name && one.value != "" => {
        @kith.Line::field(name, one.value)
      }
    ]
    for i, line in values {
      out.insert(place + i, line)
    }
  }
  out
}

///|
/// What is left of the file of `head` once its record is there: in the place
/// of the record `same` finds in it, or at its end. `lines` makes the
/// record's lines from those it replaces.
fn Ledger::put(
  self : Ledger,
  files : Array[Text],
  head : @kith.Head,
  who : @kith.Id,
  same : (@kith.Record) -> Bool,
  lines : (@kith.Record?) -> Array[@kith.Line],
) -> Result[Written, Array[@core.Fault]] {
  let path = home(head, who)
  let before = files
    .iter()
    .find_first(text => text.0 == path)
    .map(text => text.1)
  let file = @kith.File::parse(before.unwrap_or(""))
  guard file.flaws.is_empty() else {
    return Err([ for flaw in file.flaws => syntax(flaw, path~) ])
  }
  let blocks = [..file.blocks]
  // A stage or a value set back on one day is a move of its own: what counts as
  // written already is the last record of that day that says where it stands.
  let last = blocks
    .rev()
    .search_by(block => {
      block.record is Some(record) &&
      (same(record) || replaces(head, record.head))
    })
  let place = last
    .map(i => blocks.length() - 1 - i)
    .filter(i => blocks[i].record is Some(record) && same(record))
  let held = place.bind(i => blocks[i].record)
  let record = match @kith.Record::new(head, lines(held)) {
    Ok(record) => record
    Err(flaws) => return Err(flaws.map(flaw => syntax(flaw)))
  }
  if held == Some(record) {
    let before = before.unwrap()
    return Ok({
      path,
      before: Some(before),
      after: before,
      record: "\{record}",
    })
  }
  match place {
    Some(i) => blocks[i] = @kith.Block::new([..blocks[i].comments], record)
    None => blocks.push(@kith.Block::new([], record))
  }
  let after = @kith.print(blocks)
  // Only what the write adds is refused: a fault that was there is `check`'s.
  let known = self.faults().map(same_fault)
  let added = Ledger::read(
      [..files.iter().filter(text => text.0 != path), (path, after)],
    )
    .faults()
    .filter(fault => !known.contains(same_fault(fault)))
  if added.is_empty() {
    Ok({ path, before, after, record: "\{record}", })
  } else {
    Err(added)
  }
}

///|
/// Whether a record of `head`, after one of `held` on the same day, is what
/// stands.
fn replaces(head : @kith.Head, held : @kith.Head) -> Bool {
  match (head, held) {
    (Stage(on~, deal~, ..), Stage(on=day, deal=moved, ..)) =>
      on == day && deal == moved
    (Set(..), Set(..)) => head == held
    _ => false
  }
}

///|
/// What makes a fault the same one after a write moved its line.
fn same_fault(fault : @core.Fault) -> (String, String) {
  (fault.at.map_or("", at => at.file), fault.message)
}

///|
/// The stages of a new ledger, when it is given none.
pub let default_stages : Array[String] = [
  "lead", "talking", "quoted", "won", "lost",
]

///|
/// The text of a new ledger's configuration.
pub fn config(
  stages : FixedArray[String],
) -> Result[String, Array[@core.Fault]] {
  @kith.Head::read(["ledger"])
  .map_err(flaw => [flaw])
  .bind(head => {
    @kith.Record::new(
      head,
      [
        for stage in stages => @kith.Line::field("stage", stage)
      ],
    )
  })
  .map(record => "\{record}")
  .map_err(flaws => flaws.map(flaw => syntax(flaw)))
}

///|
/// Whether the configuration in `files` lists these stages.
pub fn Ledger::has_stages(self : Ledger, stages : FixedArray[String]) -> Bool {
  self.config("stage") == [..stages]
}

///|
/// Each `.kith` file of `files` that is not in the one layout, as `fmt`
/// leaves it; or every line that does not read, since a file with one cannot
/// be printed back.
pub fn layout(
  files : Array[Text],
) -> Result[Array[Written], Array[@core.Fault]] {
  let written = []
  let faults = []
  for text in files {
    let (path, before) = text
    guard path.has_suffix(".kith") else { continue }
    let file = @kith.File::parse(before)
    for flaw in file.flaws {
      faults.push(syntax(flaw, path~))
    }
    let after = @kith.print(file.blocks)
    if after != before {
      written.push({ path, before: Some(before), after, record: "", })
    }
  }
  if faults.is_empty() {
    Ok(written)
  } else {
    Err(faults)
  }
}
