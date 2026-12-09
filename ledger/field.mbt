///|
/// A field `ledger.kith` declares of every profile of one kind.
priv struct Declared {
  name : String
  purpose : String
  /// The values it may take; any for none.
  allowed : Array[String]
  many : Bool
  quoted : Bool
}

///|
/// The fields declared of `kind`, in their order.
fn Ledger::declared(self : Ledger, kind : @kith.Kind) -> Array[Declared] {
  [
    for entry in self.entries if entry.record.head is Field(of_~, name~) &&
    of_ == kind => {
      {
        name,
        purpose: entry.record.values("purpose").join(" "),
        allowed: entry.record.values("value"),
        many: !entry.record.values("many").is_empty(),
        quoted: !entry.record.values("quoted").is_empty(),
      }
    }
  ]
}

///|
/// Names as a message lists them.
fn listed(names : Array[String]) -> String {
  names.map(name => "`\{name}`").join(", ")
}

///|
/// The values a `set` gives.
fn values(record : @kith.Record) -> Array[String] {
  [
    for line in record.lines if line is Value(value) => value
  ]
}

///|
/// Rule 5: a `set` gives a field declared of its kind values it may take, with
/// a quotation where it needs one.
fn Ledger::check_fields(self : Ledger, faults : Array[@core.Fault]) -> Unit {
  let kinds : Map[@kith.Id, @kith.Kind] = Map([])
  for entry in self.entries {
    if entry.record.head is (Person(id) | Company(id) | Deal(id)) {
      kinds[id] = entry.record.head.kind()
    }
  }
  for entry in self.entries {
    guard entry.record.head is Set(about~, field~, ..) &&
      kinds.get(about) is Some(kind) else {
      continue
    }
    let bad = (code, line, message, fix) => {
      faults.push(fault(code, entry.path, line, message, fix, also=config_path))
    }
    let declared = self.declared(kind)
    guard declared.iter().find_first(one => one.name == field) is Some(one) else {
      let use_ = if declared.is_empty() {
        ""
      } else {
        "use one it does (\{listed(declared.map(one => one.name))}), or "
      }
      bad(
        NoField,
        entry.line,
        "`\{config_path}` declares no field `\{field}` of a \{kind.word()}",
        "\{use_}add a record `field \{kind.word()} \{field}` to it (`\{@core.binary} help \{@core.format_topic}`)",
      )
      continue
    }
    for i, line in entry.record.lines {
      if line is Value(value) &&
        !one.allowed.is_empty() &&
        !one.allowed.contains(value) {
        bad(
          NotAllowed,
          entry.line + i + 1,
          "`\{value}` is no value of `\{field}`",
          "use one `\{config_path}` allows (\{listed(one.allowed)}), or add `value \{value}` to the field there",
        )
      }
    }
    if !one.many && values(entry.record).length() > 1 {
      bad(
        NotAllowed,
        entry.line,
        "`\{field}` takes one value, and this gives several",
        "keep one, or add `many yes` to the field in `\{config_path}`",
      )
    }
    if one.quoted && !entry.record.lines.any(line => line is Quote(_)) {
      bad(
        Unquoted,
        entry.line,
        "`\{field}` needs a quotation, and this has none",
        "quote the words that gave the value, `--quote <words>`, and name their message, `--source <message>`",
      )
    }
  }
}

///|
/// The records that say how things stand, read once for every profile asked of.
priv struct Standing {
  /// The fields declared of the kind asked of.
  declared : Array[Declared]
  /// The last `set` of each profile's each field.
  set : Map[(@kith.Id, String), Entry]
  /// Each deal's stages with when it moved to them, in that order.
  moves : Map[@kith.Id, Array[((String, String, Int32), String)]]
}

///|
/// How the profiles of `kind` stand.
fn Ledger::standing(self : Ledger, kind : @kith.Kind) -> Standing {
  let standing : Standing = {
    declared: self.declared(kind),
    set: Map([]),
    moves: Map([]),
  }
  for entry in self.entries {
    match entry.record.head {
      Set(about~, field~, ..) =>
        if !(standing.set.get((about, field)) is Some(later) &&
          later.when() > entry.when()) {
          standing.set[(about, field)] = entry
        }
      Stage(deal~, stage~, ..) =>
        standing.moves.get_or_init(deal, () => []).push((entry.when(), stage))
      _ => ()
    }
  }
  for _, moves in standing.moves {
    moves.sort_by_key(step => step.0)
  }
  standing
}

///|
/// What is known of `id`: each declared field that has a value, the last one
/// set, and those that have none, both in the order declared.
fn Standing::known(
  self : Standing,
  id : @kith.Id,
) -> (FixedArray[@core.Known], FixedArray[@core.Wanted]) {
  let known : Array[@core.Known] = []
  let missing : Array[@core.Wanted] = []
  for one in self.declared {
    match self.set.get((id, one.name)) {
      Some(entry) =>
        known.push({
          field: one.name,
          values: FixedArray::from_array(values(entry.record)),
          date: entry.when().0,
        })
      None =>
        missing.push({
          field: one.name,
          purpose: one.purpose,
          allowed: FixedArray::from_array(one.allowed),
          quoted: one.quoted,
        })
    }
  }
  (FixedArray::from_array(known), FixedArray::from_array(missing))
}

///|
/// Where a deal stands: the stage it moved to last, and the first day it was
/// at each it reached, in that order.
fn Standing::moved(self : Standing, deal : @kith.Id) -> @core.Moved {
  let moves = self.moves.get_or_default(deal, [])
  let reached : Map[String, String] = Map([])
  for step in moves {
    if !reached.contains(step.1) {
      reached[step.1] = step.0.0
    }
  }
  {
    deal: "\{deal}",
    stage: { value: moves.last().map(step => step.1), },
    reached: FixedArray::from_array(
      [
        for stage, date in reached => { stage, date, }
      ],
    ),
  }
}

///|
/// `list`: every profile of the kind `word` names, with what is known of it and
/// the deals it is in, a deal's being itself; only those with a deal now at
/// `stage`, and with each of `fields`.
pub fn Ledger::list(
  self : Ledger,
  word : String,
  stage : String?,
  fields : FixedArray[@core.Given],
) -> @core.Answer {
  let kinds : Array[@kith.Kind] = [Person, Company, Deal]
  guard kinds.iter().find_first(kind => kind.word() == word) is Some(kind) else {
    return @core.Answer::usage("`list` takes `person`, `company` or `deal`")
  }
  let none = (what, named, there) => {
    @core.Answer::refuse(
      Unknown,
      "`\{config_path}` has no \{what} `\{named}`",
      "use one it has: \{listed(there)}",
    )
  }
  let stages = self.config("stage")
  if stage is Some(stage) && !stages.contains(stage) {
    return none("stage", stage, stages)
  }
  let standing = self.standing(kind)
  let { declared, .. } = standing
  for given in fields {
    guard declared.iter().find_first(one => one.name == given.field)
      is Some(one) else {
      return none(
        "field of a \{word}",
        given.field,
        declared.map(one => one.name),
      )
    }
    if !one.allowed.is_empty() && !one.allowed.contains(given.value) {
      return none("value of `\{given.field}`", given.value, one.allowed)
    }
  }
  let all = [
    for entry in self.entries if entry.record.head is Deal(deal) => {
      (entry.record, standing.moved(deal))
    }
  ]
  let found : Array[@core.Listed] = []
  for entry in self.entries {
    let head = entry.record.head
    guard head.kind() == kind && named(head) is Some(id) else { continue }
    let (known, _) = standing.known(id)
    let deals = [
      for deal in all if deal.0.head == head ||
      deal.0.values(word).contains("\{id}") => deal.1
    ]
    if (stage is None || deals.any(deal => deal.stage.value == stage)) &&
      fields
      .iter()
      .all(given => {
        known
        .iter()
        .any(one => one.field == given.field && one.values.contains(given.value))
      }) {
      found.push({
        id: "\{id}",
        name: entry.record.values("name").join(" "),
        known,
        deals: FixedArray::from_array(deals),
      })
    }
  }
  Listed(FixedArray::from_array(found))
}
