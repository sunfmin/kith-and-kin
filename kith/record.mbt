///|
/// A record's header: what it is and whom it names.
#derive(Eq, Debug)
pub enum Head {
  Ledger
  Field(of_~ : Kind, name~ : String)
  Store
  Member(Id)
  Person(Id)
  Company(Id)
  Deal(Id)
  Collect(chat~ : Chat, from~ : Date, until~ : Date?)
  Aside(chat~ : Chat, until~ : Date?)
  Talk(on~ : Date, person~ : Id, by~ : Id)
  Fact(on~ : Date, about~ : Id, by~ : Id)
  Promise(on~ : Date, id~ : PromiseId, from~ : Id, to~ : Id, due~ : Due?)
  Done(on~ : Date, id~ : PromiseId)
  Drop(on~ : Date, id~ : PromiseId)
  Stage(on~ : Date, deal~ : Id, stage~ : String, by~ : Id)
  Set(on~ : Date, about~ : Id, field~ : String, by~ : Id)
  Reviewed(on~ : Date, chat~ : Chat, seq~ : Int32, by~ : Id)
}

///|
/// A line of a record, under its header. A `Field` is a profile's or the
/// configuration's; text, quotations and sources are the journal's, and values
/// a `set`'s alone; a comment is anyone's.
#derive(Eq, Debug)
pub enum Line {
  Field(String, String)
  Value(String)
  Text(String)
  Quote(String)
  From(Source)
  Comment(String)
}

///|
/// A record: its header and its lines, in the order they are written.
#derive(Eq, Debug)
pub struct Record {
  head : Head
  lines : FixedArray[Line]
}

///|
/// What keeps a line from being read: the line, counted from 1 (a record's
/// header being 1 when the record is not read from a file), and its fix.
#derive(Eq, Debug)
pub struct Flaw {
  line : Int32
  message : String
  fix : String
}

///|
pub fn Head::kind(self : Head) -> Kind {
  match self {
    Ledger => Ledger
    Field(..) => Field
    Store => Store
    Member(_) => Member
    Person(_) => Person
    Company(_) => Company
    Deal(_) => Deal
    Collect(..) => Collect
    Aside(..) => Aside
    Talk(..) => Talk
    Fact(..) => Fact
    Promise(..) => Promise
    Done(..) => Done
    Drop(..) => Drop
    Stage(..) => Stage
    Set(..) => Set
    Reviewed(..) => Reviewed
  }
}

///|
/// The day of a journal's record; `None` for the rest.
pub fn Head::on(self : Head) -> Date? {
  match self {
    Talk(on~, ..)
    | Fact(on~, ..)
    | Promise(on~, ..)
    | Done(on~, ..)
    | Drop(on~, ..)
    | Stage(on~, ..)
    | Set(on~, ..)
    | Reviewed(on~, ..) => Some(on)
    _ => None
  }
}

///|
/// The header as it is written.
pub impl Show for Head with fn to_string(self) {
  let word = self.kind().word()
  match self {
    Ledger | Store => word
    Field(of_~, name~) => "\{word} \{of_.word()} \{name}"
    Member(id) | Person(id) | Company(id) | Deal(id) => "\{word} \{id}"
    Collect(chat~, from~, until~) => {
      let last = until.map_or("", day => " until \{day}")
      "\{word} \{chat.channel} \{chat.id} by \{chat.by} from \{from}\{last}"
    }
    Aside(chat~, until~) => {
      let last = until.map_or("", day => " until \{day}")
      "\{word} \{chat.channel} \{chat.id} by \{chat.by}\{last}"
    }
    Talk(on~, person=about, by~) | Fact(on~, about~, by~) =>
      "\{on} \{word} \{about} by \{by}"
    Promise(on~, id~, from~, to~, due~) => {
      let last = due.map_or("", due => " due \{due}")
      "\{on} \{word} \{id} \{from} -> \{to}\{last}"
    }
    Done(on~, id~) | Drop(on~, id~) => "\{on} \{word} \{id}"
    Stage(on~, deal=about, stage=what, by~)
    | Set(on~, about~, field=what, by~) =>
      "\{on} \{word} \{about} \{what} by \{by}"
    Reviewed(on~, chat~, seq~, by~) =>
      "\{on} \{word} \{chat} to \{seq} by \{by}"
  }
}

///|
/// Why a word of a header cannot be read.
priv suberror Unread {
  Unread(String)
}

///|
/// What `read` makes of `word`, or `Unread` saying `what` it must be.
fn[T] must(
  word : String,
  what : String,
  read : (StringView) -> T?,
) -> T raise Unread {
  match read(word) {
    Some(value) => value
    None => raise Unread("`\{word}` is not \{what}")
  }
}

///|
/// The chat of `channel` that its member `by` names `chat`.
fn chat_of(channel : String, chat : String, by : Id) -> Chat raise Unread {
  must(chat, "a chat of `\{channel}`: \{chat_is}", chat => {
    Chat::new(channel, by.text, chat)
  })
}

///|
/// The name of a declared field `text` is: `list` takes one as `name=value`.
fn word_of(text : StringView) -> StringView? {
  if text != "" && !text.any(c => c.is_whitespace() || c == '=') {
    Some(text)
  } else {
    None
  }
}

///|
/// The header whose words these are. Each word is read by itself, so one
/// given by a caller that holds a space is refused, never read as two.
pub fn Head::read(words : Array[String]) -> Result[Head, Flaw] {
  let id = word => must(word, id_is, Id::parse)
  let day = word => must(word, "a day there is, `YYYY-MM-DD`", Date::parse)
  let promise_id = word => {
    must(
      word,
      "a promise's id: `P`, then lowercase letters and digits",
      PromiseId::parse,
    )
  }
  let kind = Kind::all().filter(kind => {
    words.get(0) == Some(kind.word()) || words.get(1) == Some(kind.word())
  })
  try {
    let head : Head = match words {
      ["ledger"] => Ledger
      ["store"] => Store
      ["field", of_, name] =>
        Field(
          of_=must(of_, "what has fields: `person`, `company` or `deal`", word => {
            let has : Array[Kind] = [Person, Company, Deal]
            has.iter().find_first(kind => word == kind.word())
          }),
          name=must(name, "a field's name, one word with no `=`", word_of).to_owned(),
        )
      ["member", who] => Member(id(who))
      ["person", who] => Person(id(who))
      ["company", who] => Company(id(who))
      ["deal", what] => Deal(id(what))
      ["collect", channel, chat, "by", by, "from", from, .. rest] if rest
        is ([] | ["until", _]) => {
        let chat = chat_of(channel, chat, id(by))
        let from = day(from)
        let until = if rest is [_, until] { Some(day(until)) } else { None }
        if until is Some(until) && until < from {
          raise Unread("it ends, \{until}, before it starts, \{from}")
        }
        Collect(chat~, from~, until~)
      }
      ["aside", channel, chat, "by", by, .. rest] if rest is ([] | ["until", _]) =>
        Aside(
          chat=chat_of(channel, chat, id(by)),
          until=if rest is [_, until] { Some(day(until)) } else { None },
        )
      [on, "talk", who, "by", by] => Talk(on=day(on), person=id(who), by=id(by))
      [on, "fact", about, "by", by] =>
        Fact(on=day(on), about=id(about), by=id(by))
      [on, "promise", promised, from, "->", to, .. rest] if rest
        is ([] | ["due", _]) => {
        let on = day(on)
        let due = if rest is [_, due] {
          Some(
            must(
              due,
              "a day there is, `YYYY-MM-DD`, or a time with its offset, `YYYY-MM-DDThh:mm+hh:mm`",
              Due::parse,
            ),
          )
        } else {
          None
        }
        if due is Some(due) && due.day < on {
          raise Unread("it is due, \{due}, before it was made, \{on}")
        }
        Promise(on~, id=promise_id(promised), from=id(from), to=id(to), due~)
      }
      [on, "done", promised] => Done(on=day(on), id=promise_id(promised))
      [on, "drop", promised] => Drop(on=day(on), id=promise_id(promised))
      [on, "stage", deal, stage, "by", by] => {
        if stage == "" || stage.any(c => c.is_whitespace()) {
          raise Unread("`\{stage}` is not a stage, one word")
        }
        Stage(on=day(on), deal=id(deal), stage~, by=id(by))
      }
      [on, "set", about, field, "by", by] =>
        Set(
          on=day(on),
          about=id(about),
          field=must(field, "a field's name, one word with no `=`", word_of).to_owned(),
          by=id(by),
        )
      [on, "reviewed", chat, "to", seq, "by", by] =>
        Reviewed(
          on=day(on),
          chat=must(chat, "a chat, `<channel>:<member>/<chat>`", Chat::parse),
          seq=must(seq, "a line's `seq`, a number from 1", seq => {
            digits(seq).filter(n => n >= 1 && seq[:1] != "0")
          }),
          by=id(by),
        )
      _ =>
        raise Unread(
          if kind is [kind, ..] {
            "the header of a `\{kind.word()}` does not read"
          } else {
            "`\{words.join(" ")}` is no record's header"
          },
        )
    }
    Ok(head)
  } catch {
    Unread(message) =>
      Err({
        line: 1,
        message,
        fix: match kind {
          [kind, ..] => "write it as `\{kind.form()}`"
          [] => {
            let words = Kind::all().map(kind => "`\{kind.word()}`").join(", ")
            "start a record with one of \{words}, those of the journal after their date; indent the lines of a record"
          }
        },
      })
  }
}

///|
/// What is not text at a line's ends: never a full-width space, with which
/// Chinese text may be indented.
let blanks : String = " \t\r"

///|
/// The lines that say `text`, one each; the blank lines around it are
/// dropped, and the blanks that end a line.
pub fn Line::text(text : String) -> Array[Line] {
  let lines = text
    .split("\n")
    .map(line => line.trim_end(chars=blanks))
    .to_array()
  let first = lines.search_by(line => line != "").unwrap_or(lines.length())
  while lines is [.., ""] {
    lines.unsafe_pop() |> ignore
  }
  lines.iter().drop(first).map(line => Line::Text(line.to_owned())).to_array()
}

///|
/// A field's line. Its record says whether it takes it.
pub fn Line::field(name : String, value : String) -> Line {
  Field(name, value.trim(chars=blanks).to_owned())
}

///|
/// A comment: what follows its `;`, on one line.
pub fn Line::comment(text : String) -> Line {
  Comment(comment(text.replace_all(old="\n", new=" ")))
}

///|
fn comment(text : StringView) -> String {
  text.trim_end(chars=blanks).to_owned()
}

///|
/// A quotation, its words on one line; a `Flaw` when it holds none or more.
pub fn Line::quote(text : StringView) -> Result[Line, Flaw] {
  one_line(
    text, "a quotation", "quote the message's own words after `>`", "quote each line of the message as a quotation of its own",
  ).map(words => Quote(words))
}

///|
/// A value a `set` gives its field, on one line; a `Flaw` when it is empty or
/// on more.
pub fn Line::value(text : StringView) -> Result[Line, Flaw] {
  one_line(
    text, "a value", "write the value after `=`", "write it on one line, or each line as a value of its own",
  ).map(words => Value(words))
}

///|
/// The words of `text`, which is `what`, on one line; or its flaw, with the fix
/// of an empty one or of one with several lines.
fn one_line(
  text : StringView,
  what : String,
  empty : String,
  several : String,
) -> Result[String, Flaw] {
  let words = text.trim(chars=blanks)
  if words == "" {
    Err({
      line: 1,
      message: "\{what} with no words",
      fix: "\{empty}, or delete the line",
    })
  } else if words.contains("\n") {
    Err({ line: 1, message: "\{what} of several lines", fix: several, })
  } else {
    Ok(words.to_owned())
  }
}

///|
/// The line that names the message `text` as a source.
pub fn Line::source(text : StringView) -> Result[Line, Flaw] {
  match Source::parse(text) {
    Some(source) => Ok(From(source))
    None =>
      Err({
        line: 1,
        message: "`\{text}` names no message",
        fix: "write it as `source <channel>:<member>/<chat>/<message id>`; for a line of text that begins with `source`, write `\\` before it",
      })
  }
}

///|
/// A line of text as it is written in a record of `head`: one that would read
/// as something else has a `\` before it.
fn written(text : String, head : Head) -> String {
  if text is ("" | [' ' | '\t' | '\r' | ';' | '\\' | '>', ..]) ||
    (text is ['=', ..] && head is Set(..)) ||
    first_word(text).0 == "source" {
    "\\\{text}"
  } else {
    text
  }
}

///|
/// The first word of `text`, and what follows it.
fn first_word(text : StringView) -> (StringView, StringView) {
  match text.find_by(c => c is (' ' | '\t')) {
    Some(end) => (text[:end], text[end:].trim(chars=blanks))
    None => (text, "")
  }
}

///|
/// The record of this header and these lines, or every reason it cannot be:
/// a line its kind does not take, a field missing or given twice, nothing
/// said.
pub fn Record::new(
  head : Head,
  lines : Array[Line],
) -> Result[Record, Array[Flaw]] {
  let kind = head.kind()
  let word = kind.word()
  let fields = kind.fields()
  let flaws = []
  let given : Map[String, Int32] = Map([])
  let says = kind is (Talk | Fact | Promise)
  for i, line in lines {
    let flaw = (message, fix) => flaws.push({ line: i + 2, message, fix, })
    match line {
      Comment(_) => ()
      Field(name, value) =>
        match fields.search_by(field => field.name == name) {
          None => flaw("a `\{word}` has no field `\{name}`", takes(kind))
          Some(at) => {
            let field = fields[at]
            if value == "" {
              flaw(
                "`\{name}` has no value",
                "write its value after it, or delete the line",
              )
            } else if value.contains("\n") {
              flaw("`\{name}` has several lines", "write its value on one line")
            } else if field.refuses(value) is Some(what) {
              flaw("`\{name}` is `\{value}`", "give it \{what}")
            }
            let before = given.get_or_default(name, 0)
            if before > 0 && !field.many {
              flaw("`\{name}` is given twice", "keep one of them")
            }
            given[name] = before + 1
          }
        }
      Text(_) | Quote(_) | From(_) =>
        if !fields.is_empty() || kind is (Collect | Aside) {
          flaw("a `\{word}` has no line of text", takes(kind))
        }
      Value(_) =>
        if !(kind is Set) {
          flaw("a `\{word}` gives no value", takes(kind))
        }
    }
  }
  for field in fields {
    if field.required && !given.contains(field.name) {
      flaws.push({
        line: 1,
        message: "the `\{word}` has no `\{field.name}`",
        fix: "add the field `\{field.name}`: \{field.help}",
      })
    }
  }
  if kind is Set && !lines.any(line => line is Value(_)) {
    flaws.push({
      line: 1,
      message: "the `\{word}` gives no value",
      fix: "write the value after `=`, on a line of its own",
    })
  }
  if says && !lines.any(line => line is Text(text) && text != "") {
    flaws.push({
      line: 1,
      message: "the `\{word}` says nothing",
      fix: "write what it came to under its header, in a line of text",
    })
  }
  if flaws.is_empty() {
    Ok({ head, lines: FixedArray::from_array(lines), })
  } else {
    Err(flaws)
  }
}

///|
/// What to write in a record of `kind`, as a flaw's fix.
fn takes(kind : Kind) -> String {
  match kind.fields() {
    [] => "delete the line, or make it a comment with `;`"
    fields =>
      "use one of its fields, \{fields.map(field => "`\{field.name}`").join(", ")}, or make the line a comment with `;`"
  }
}

///|
/// The values of the record's field `name`, in order.
pub fn Record::values(self : Record, name : String) -> Array[String] {
  [
    for line in self.lines if line is Field(field, value) && field == name =>
      value
  ]
}

///|
/// The text of the record, its lines joined.
pub fn Record::text(self : Record) -> String {
  [ for line in self.lines if line is Text(text) => text ].join("\n")
}

///|
/// The record with no comment in it: what it says.
pub fn Record::said(self : Record) -> Record {
  {
    ..self,
    lines: FixedArray::from_array(
      [
        for line in self.lines if !(line is Comment(_)) => line
      ],
    ),
  }
}

///|
/// The record as it is laid out, ending in a newline.
pub impl Show for Record with fn to_string(self) {
  let width = self.lines.fold(init=0, (width, line) => {
    if line is Field(name, _) && name.length() > width {
      name.length()
    } else {
      width
    }
  })
  let out = StringBuilder()
  out.write_string("\{self.head}\n")
  for line in self.lines {
    let line = match line {
      Field(name, value) => "\{name.pad_end(width, ' ')}  \{value}"
      Value(value) => "= \{value}"
      Text(text) => written(text, self.head)
      Quote(words) => "> \{words}"
      From(source) => "source \{source}"
      Comment(text) => ";\{text}"
    }
    out.write_string("  \{line}\n")
  }
  out.to_string()
}
