///|
/// What a line of a raw file says: a message, or something of an earlier one,
/// named by its id.
priv enum Event {
  Message(
    id~ : String?,
    at~ : String,
    sender~ : String,
    name~ : String,
    kind~ : String,
    text~ : String,
  )
  File(of_~ : String)
  Transcript(of_~ : String, text~ : String)
  Recalled(of_~ : String)
}

///|
/// Why a raw line does not read.
priv suberror NotRaw {
  NotRaw(String)
}

///|
/// The value of `name` as `read` takes it; `what` it must be otherwise.
fn[T] take(
  object : Map[String, Json],
  name : String,
  what : String,
  read : (Json) -> T?,
) -> T raise NotRaw {
  guard object.get(name) is Some(value) && read(value) is Some(value) else {
    raise NotRaw("`\{name}` is not \{what}")
  }
  value
}

///|
fn text_of(json : Json) -> String? {
  if json is String(text) {
    Some(text)
  } else {
    None
  }
}

///|
/// A whole number from `least`, as JSON holds one exactly.
fn whole(json : Json, least : Double, most : Double) -> Double? {
  if json is Number(n, ..) && n >= least && n <= most && n == n.floor() {
    Some(n)
  } else {
    None
  }
}

///|
/// The object `json` is, when it has no key but `keys`.
fn object_of(
  json : Json,
  what : String,
  keys : Array[String],
) -> Map[String, Json] raise NotRaw {
  guard json is Object(object) else { raise NotRaw("\{what} is not an object") }
  for key, _ in object {
    if !keys.contains(key) {
      raise NotRaw("\{what} has no `\{key}`")
    }
  }
  object
}

///|
/// The `seq` of a raw line and what it says.
fn read_raw(line : String) -> (Int32, Event) raise NotRaw {
  let json = @json.parse(line) catch { _ => raise NotRaw("it is not JSON") }
  guard json is Object(object) else { raise NotRaw("it is not an object") }
  let seq = take(object, "seq", "a whole number from 1", json => {
    whole(json, 1, 999999999).map(n => n.to_int())
  })
  fn only(keys : Array[String]) raise NotRaw {
    ignore(object_of(json, "the line", [..keys, "seq", "line"]))
  }

  fn id() raise NotRaw {
    take(object, "of", "a message's id", text_of)
  }

  let event : Event = match object.get("line") {
    Some(String("message")) => {
      only(["id", "at", "sender", "kind", "text", "fields"])
      let (sender, name) = match object.get("sender") {
        Some(Null) => ("", "")
        sender => {
          let sender = object_of(sender.unwrap_or(Json::null()), "`sender`", [
            "id", "name",
          ])
          (
            take(sender, "id", "a string", text_of),
            take(sender, "name", "a string", text_of),
          )
        }
      }
      guard object.get("fields") is (None | Some(Object(_))) else {
        raise NotRaw("`fields` is not an object")
      }
      Message(
        id=take(object, "id", "a string or null", json => {
          if json is Null {
            Some(None)
          } else {
            text_of(json).map(text => Some(text))
          }
        }),
        at=take(object, "at", "a time in UTC, `YYYY-MM-DDThh:mm:ssZ`", time),
        sender~,
        name~,
        kind=take(object, "kind", "a string", text_of),
        text=take(object, "text", "a string", text_of),
      )
    }
    Some(String("file")) => {
      only(["of", "sha256", "size", "content_type", "name"])
      take(object, "sha256", "64 hexadecimal digits", json => {
        text_of(json).filter(text => hash(text))
      })
      |> ignore
      take(object, "size", "a whole number of bytes", json => {
        whole(json, 0, 9007199254740991)
      })
      |> ignore
      take(object, "content_type", "a string", text_of) |> ignore
      take(object, "name", "a string", text_of) |> ignore
      File(of_=id())
    }
    Some(String("transcript")) => {
      only(["of", "text", "by"])
      take(object, "by", "a string", text_of) |> ignore
      Transcript(of_=id(), text=take(object, "text", "a string", text_of))
    }
    Some(String("recalled")) => {
      only(["of"])
      Recalled(of_=id())
    }
    _ =>
      raise NotRaw(
        "`line` is none of \"message\", \"file\", \"transcript\" and \"recalled\"",
      )
  }
  (seq, event)
}

///|
/// The time `json` writes, RFC 3339 in UTC to the second or finer.
fn time(json : Json) -> String? {
  fn two(text : StringView, most : String) {
    text.length() == 2 &&
    text.all(c => c is ('0'..<='9')) &&
    text.lexical_compare(most) <= 0
  }

  guard text_of(json) is Some(text) &&
    text.strip_suffix("Z") is Some(rest) &&
    rest.split_once("T") is Some((day, clock)) &&
    @kith.Date::parse(day) is Some(_) &&
    clock.split(":").to_array() is [h, m, s] &&
    two(h, "23") &&
    two(m, "59") else {
    None
  }
  let (s, fraction) = s.split_once(".").unwrap_or((s, "0"))
  guard two(s, "60") &&
    !fraction.is_empty() &&
    fraction.all(c => c is ('0'..<='9')) else {
    None
  }
  Some(text)
}

///|
/// A message of a chat with what later lines said of it.
#derive(Debug)
pub struct Message {
  /// Its id; none for one the channel gave none, which no `source` can name.
  id : String?
  seq : Int32
  at : String
  sender : String
  sender_name : String
  kind : String
  text : String
  transcripts : FixedArray[String]
  recalled : Bool
}

///|
/// The day the message was sent, UTC's.
fn Message::day(self : Message) -> @kith.Date {
  @kith.Date::parse(self.at[:10]).unwrap()
}

///|
/// A chat as its raw files hold it: its messages, by `seq`, and its last
/// line's `seq`, 0 for none.
#derive(Debug)
pub struct Collected {
  chat : @kith.Chat
  /// One of its files.
  path : String
  messages : FixedArray[Message]
  last : Int32
}

///|
/// A raw file: its month, its path and its text.
priv struct Month {
  month : String
  path : String
  text : String
}

///|
/// The chat these raw files hold, its faults added to `faults`. The order of
/// its lines, and the message each is of, are judged only once every line reads:
/// one that does not is missed by the others.
fn collect(
  chat : @kith.Chat,
  months : Array[Month],
  faults : Array[@core.Fault],
) -> Collected {
  let lines = []
  let before = faults.length()
  let back = "put the file back as `git log -p -- <file>` shows it was: only the tool writes raw files"
  for file in months {
    let mut last = 0
    let mut number = 0
    let bad = (line, message) => {
      faults.push(fault(RawLine, file.path, line, message, back))
    }
    for line in file.text.strip_suffix("\n").unwrap_or(file.text).split("\n") {
      number += 1
      let (seq, event) = read_raw(line.to_owned()) catch {
        NotRaw(why) => {
          bad(number, "this line is not the tool's: \{why}")
          continue
        }
      }
      if event is Message(at~, ..) && at[:7] != file.month {
        bad(number, "a message of \{at[:7]} in the file of \{file.month}")
      }
      if seq <= last {
        faults.push(
          fault(
            RawSeq,
            file.path,
            number,
            "`seq` \{seq} comes after \{last}",
            back,
          ),
        )
      }
      last = seq
      lines.push((seq, file, number, event))
    }
    if !file.text.has_suffix("\n") {
      bad(number, "the file ends in the middle of a line")
    }
  }
  lines.sort_by_key(line => line.0)
  let whole = faults.length() == before
  let messages : Array[Message] = []
  let months_of : Map[String, String] = Map([])
  let transcripts : Map[String, Array[String]] = Map([])
  let recalled : Map[String, Unit] = Map([])
  let mut last = 0
  for line in lines {
    let (seq, file, number, event) = line
    if whole && !follows(last, seq) {
      let message = if seq == last {
        "`seq` \{seq} is there twice"
      } else {
        "`seq` \{seq} follows \{last}: the lines between are missing"
      }
      faults.push(fault(RawSeq, file.path, number, message, back))
    }
    last = seq
    let known = id => {
      match months_of.get(id) {
        Some(month) if month == file.month => ()
        Some(month) =>
          faults.push(
            fault(
              RawLine,
              file.path,
              number,
              "this line is of `\{id}`, a message of \{month}, and belongs in that month's file",
              back,
            ),
          )
        None if !whole => ()
        None =>
          faults.push(
            fault(
              RawLine,
              file.path,
              number,
              "this line is of `\{id}`, which no line before it holds",
              back,
            ),
          )
      }
    }
    match event {
      Message(id~, at~, sender~, name~, kind~, text~) => {
        messages.push({
          id,
          seq,
          at,
          sender,
          sender_name: name,
          kind,
          text,
          transcripts: [],
          recalled: false,
        })
        if id is Some(id) {
          months_of[id] = file.month
        }
      }
      File(of_~) => known(of_)
      Transcript(of_~, text~) => {
        known(of_)
        transcripts.get_or_init(of_, () => []).push(text)
      }
      Recalled(of_~) => {
        known(of_)
        recalled[of_] = ()
      }
    }
  }
  let messages = [
    for message in messages => {
      let id = message.id.unwrap_or("")
      {
        ..message,
        transcripts: FixedArray::from_array(transcripts.get_or_default(id, [])),
        recalled: recalled.contains(id),
      }
    }
  ]
  {
    chat,
    path: months[0].path,
    messages: FixedArray::from_array(messages),
    last,
  }
}

///|
/// The fault of the raw file `path` when `now` does not begin with all that
/// was `pushed` of it, at the first line that differs.
fn grew(path : String, pushed : String, now : String) -> @core.Fault? {
  guard !now.has_prefix(pushed) else { None }
  Some(
    fault(
      RawChanged,
      path,
      different(pushed, now).unwrap_or(1),
      "this line was pushed and is changed or gone: a raw file only grows",
      "put the line back as `git show @{upstream}:\{path}` has it",
    ),
  )
}
