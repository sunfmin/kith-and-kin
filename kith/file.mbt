///|
/// What stands between two blank lines of a file: comments of their own, then
/// a record, either of them alone or both.
#derive(Eq, Debug)
pub struct Block {
  comments : FixedArray[String]
  record : Record?
}

///|
/// The block of `comments`, each what follows its `;`, above `record`.
pub fn Block::new(comments : Array[String], record : Record) -> Block {
  {
    comments: FixedArray::from_array(
      [
        for text in comments => comment(text.replace_all(old="\n", new=" "))
      ],
    ),
    record: Some(record),
  }
}

///|
/// A file read: its blocks, the line each one's record starts at (0 for one
/// of comments alone), and what could not be read. A file with a flaw is
/// never printed back: its blocks lack what the flaw names.
pub struct File {
  blocks : FixedArray[Block]
  starts : FixedArray[Int32]
  flaws : FixedArray[Flaw]
}

///|
/// The file `text` holds, with every flaw in it.
pub fn File::parse(text : String) -> File {
  let blocks = []
  let starts = []
  let flaws = []
  // The block being read: its comments, its header's words and line, and the
  // lines under it as they are written.
  let comments = []
  let mut head : (Int32, Array[String])? = None
  let under = []
  let close = () => {
    let record = match head {
      None => None
      Some((start, words)) => {
        let found = read(words, under)
        match found {
          Ok(record) => Some(record)
          Err(found) => {
            for flaw in found {
              flaws.push({ ..flaw, line: start + flaw.line - 1, })
            }
            None
          }
        }
      }
    }
    if record is Some(_) || !comments.is_empty() {
      blocks.push({ comments: FixedArray::from_array(comments), record, })
      starts.push(if record is Some(_) { head.unwrap().0 } else { 0 })
    }
    comments.clear()
    head = None
    under.clear()
  }
  let mut number = 0
  for line in text.split("\n") {
    number += 1
    let words = line.trim(chars=blanks)
    let indented = line is [' ' | '\t' | '\r', ..]
    match (words, head) {
      ("", _) => close()
      ([';', .. rest], None) => comments.push(comment(rest))
      ([';', ..], Some(_)) => under.push(words)
      (_, None) if indented =>
        flaws.push({
          line: number,
          message: "an indented line with no record above it",
          fix: "put it under its record's header with no blank line between: a blank line ends a record, and one of its text is written `\\`",
        })
      (_, Some(_)) if indented => under.push(words)
      _ => {
        if head is Some(_) {
          close()
        }
        let words = words.replace_all(old="\t", new=" ").split(" ")
        head = Some(
          (number, [ for word in words if word != "" => word.to_owned() ]),
        )
      }
    }
  }
  close()
  {
    blocks: FixedArray::from_array(blocks),
    starts: FixedArray::from_array(starts),
    flaws: FixedArray::from_array(flaws),
  }
}

///|
/// The record of a header's words and the lines under it, or its flaws, each
/// at its line counted from the header, 1.
fn read(
  words : Array[String],
  under : Array[StringView],
) -> Result[Record, Array[Flaw]] {
  let head = match Head::read(words) {
    Ok(head) => head
    Err(flaw) => return Err([flaw])
  }
  let fields = !head.kind().fields().is_empty()
  let flaws = []
  let lines = []
  for i, line in under {
    let read : Result[Line, Flaw] = match line {
      [';', .. rest] => Ok(Comment(comment(rest)))
      _ if fields => {
        let (name, value) = first_word(line)
        Ok(Field(name.to_owned(), value.to_owned()))
      }
      ['\\', .. rest] => Ok(Text(rest.to_owned()))
      ['>', .. rest] => Line::quote(rest)
      ['=', .. rest] if head is Set(..) => Line::value(rest)
      _ =>
        match first_word(line) {
          ("source", rest) => Line::source(rest)
          _ => Ok(Text(line.to_owned()))
        }
    }
    match read {
      Ok(line) => lines.push(line)
      Err(flaw) => flaws.push({ ..flaw, line: i + 2, })
    }
  }
  if flaws.is_empty() {
    Record::new(head, lines)
  } else {
    Err(flaws)
  }
}

///|
/// `blocks` in the one layout: a blank line between two, a record's lines
/// indented by two spaces, a profile's values in a column.
pub fn print(blocks : ArrayView[Block]) -> String {
  blocks
  .map(block => {
    let comments = [ for text in block.comments => ";\{text}\n" ].join("")
    comments + block.record.map_or("", record => "\{record}")
  })
  .join("\n")
}
