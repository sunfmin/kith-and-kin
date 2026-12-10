///|
/// The last day each person was in touch: by a `talk`, or by a raw message of
/// the chat with them or sent by them, its day UTC's.
fn Ledger::contacts(self : Ledger) -> Map[@kith.Id, @kith.Date] {
  let last : Map[@kith.Id, @kith.Date] = Map([])
  let seen = (id, day) => {
    if !(last.get(id) is Some(known) && known >= day) {
      last[id] = day
    }
  }
  let people : Map[String, @kith.Id] = Map([])
  for entry in self.entries {
    match entry.record.head {
      Talk(on~, person~, ..) => seen(person, on)
      Person(id) =>
        for wechat in entry.record.values("wechat") {
          people["wechat \{wechat}"] = id
        }
      _ => ()
    }
  }
  for chat in self.chats {
    let { channel, id, .. } = chat.chat
    let other = people.get("\{channel} \{id}")
    for message in chat.messages {
      // A notice of the channel's has no sender, and is no contact.
      guard message.sender != "" else { continue }
      if other is Some(person) {
        seen(person, message.day())
      } else if people.get("\{channel} \{message.sender}") is Some(person) {
        seen(person, message.day())
      }
    }
  }
  last
}

///|
/// The open promises that `wanted` takes, each with when it is due, the
/// soonest due first, those with no day last.
fn Ledger::open(
  self : Ledger,
  now : @kith.Now,
  wanted : (@core.Promised) -> Bool,
) -> Array[(@core.Promised, @kith.Due?)] {
  let (made, settled) = self.settle()
  let open : Array[(@core.Promised, @kith.Due?)] = []
  for id, entry in made {
    guard !settled.contains(id) &&
      entry.record.head is Promise(on~, from~, to~, due~, ..) else {
      continue
    }
    let promised : @core.Promised = {
      promise: "\{id}",
      date: "\{on}",
      from: "\{from}",
      to: "\{to}",
      due: { value: due.map(due => "\{due}"), },
      overdue: due is Some(due) && due.past(now),
      text: entry.record.text(),
    }
    if wanted(promised) {
      open.push((promised, due))
    }
  }
  // Of one day, what is due at a time comes before what its end is for.
  open.sort_by_key(one => {
    let (promised, due) = one
    (
      due.map_or("9999-99-99", due => "\{due.day}"),
      due.bind(due => due.second).unwrap_or(no_time),
      promised.date,
      promised.promise,
    )
  })
  open
}

///|
/// Sorts after every time.
let no_time : Int64 = 0x7fffffffffffffffL

///|
/// The promises alone, as an answer lists them.
fn promised(
  open : Array[(@core.Promised, @kith.Due?)],
) -> FixedArray[@core.Promised] {
  FixedArray::from_iter(open.iter().map(one => one.0))
}

///|
/// `promises`: the open ones, only those overdue, only those of one member,
/// made or received.
pub fn Ledger::promises(
  self : Ledger,
  now : @kith.Now,
  overdue~ : Bool,
  by~ : String?,
) -> @core.Answer {
  if by is Some(by) &&
    !(@kith.Id::parse(by) is Some(id) && self.profile(id, [Member]) is Some(_)) {
    return unknown(by, "member")
  }
  Promises(
    promised(
      self.open(now, promised => {
        (!overdue || promised.overdue) &&
        (by is None || by == Some(promised.from) || by == Some(promised.to))
      }),
    ),
  )
}

///|
fn unknown(id : String, what : String) -> @core.Answer {
  @core.Answer::refuse(
    Unknown,
    "no \{what} is `\{id}`",
    "find the id by a name: `grep -r <name> members people companies deals` in the ledger",
  )
}

///|
/// `quiet`: who was not in touch for `days` days or more, or ever, the
/// longest first.
pub fn Ledger::quiet(
  self : Ledger,
  today : @kith.Date,
  days : Int32,
) -> @core.Answer {
  let contacts = self.contacts()
  let found : Array[@core.Silent] = []
  for entry in self.entries {
    guard entry.record.head is Person(id) else { continue }
    let last = contacts.get(id)
    let since = last.map(day => today.since(day))
    if since is Some(since) && !quiet(since, days) {
      continue
    }
    found.push({
      person: "\{id}",
      name: entry.record.values("name").join(" "),
      last_contact: { value: last.map(day => "\{day}"), },
      days: { value: since, },
    })
  }
  found.sort_by_key(silent => {
    (silent.last_contact.value.unwrap_or(""), silent.person)
  })
  Quiet(FixedArray::from_array(found))
}

///|
/// The records `wanted` takes, the newest first, at most `limit`, and how
/// many there are.
fn Ledger::newest(
  self : Ledger,
  limit : Int32,
  wanted : (@kith.Record) -> Bool,
) -> (FixedArray[@core.Cited], Int32) {
  let found = [
    for entry in self.entries if entry.writer is Some(_) && wanted(entry.record) =>
      entry
  ]
  found.sort_by((a, b) => b.when().compare(a.when()))
  let cited = found
    .iter()
    .take(limit)
    .map(entry => {
      let cited : @core.Cited = {
        file: entry.path,
        line: entry.line,
        record: "\{entry.record}",
      }
      cited
    })
    .to_array()
  (FixedArray::from_array(cited), found.length())
}

///|
/// `show`: the profile of `id`, and what the journal and the raw files say of
/// it. A company is its people and its deals too, a deal its people and its
/// company.
pub fn Ledger::show(
  self : Ledger,
  now : @kith.Now,
  id : String,
  limit : Int32,
) -> @core.Answer {
  guard @kith.Id::parse(id) is Some(asked) &&
    self.profile(asked, [Person, Company, Deal]) is Some(profile) else {
    return unknown(id, "person, company or deal")
  }
  let record = profile.record
  let about : Map[String, Unit] = Map([(id, ())])
  match record.head {
    Company(_) =>
      for entry in self.entries {
        if entry.record.head is (Person(of_) | Deal(of_)) &&
          entry.record.values("company").contains(id) {
          about["\{of_}"] = ()
        }
      }
    Deal(_) =>
      for of_ in [..record.values("person"), ..record.values("company")] {
        about[of_] = ()
      }
    _ => ()
  }
  let has = id => about.contains("\{id}")
  let (made, _) = self.settle()
  let mentions = (record : @kith.Record) => {
    match record.head {
      Talk(person~, ..) => has(person)
      Fact(about~, ..) | Set(about~, ..) => has(about)
      Promise(from~, to~, ..) => has(from) || has(to)
      Done(id~, ..) | Drop(id~, ..) =>
        made.get(id) is Some(promise) &&
        promise.record.head is Promise(from~, to~, ..) &&
        (has(from) || has(to))
      Stage(deal~, ..) => has(deal)
      _ => false
    }
  }
  let standing = self.standing(record.head.kind())
  let (known, missing) = standing.known(asked)
  let chats : Array[@core.Read] = []
  let mut last : @kith.Date? = None
  let contacts = self.contacts()
  for entry in self.entries {
    match entry.record.head {
      Person(person) if has(person) => {
        if contacts.get(person) is Some(day) &&
          !(last is Some(later) && later > day) {
          last = Some(day)
        }
        for chat in self.chats {
          if entry.record.values(chat.chat.channel).contains(chat.chat.id) {
            chats.push({
              chat: "\{chat.chat}",
              seq: chat.last,
              reviewed: self.reviewed(chat.chat),
            })
          }
        }
      }
      _ => ()
    }
  }
  let (records, _) = self.newest(limit, mentions)
  Shown({
    kind: record.head.kind().word(),
    id,
    fields: FixedArray::from_array(
      [
        for line in record.lines if line is Field(field, value) => {
          let given : @core.Given = { field, value, }
          given
        }
      ],
    ),
    known,
    missing,
    stage: standing.moved(asked).stage,
    last_contact: { value: last.map(day => "\{day}"), },
    promises: promised(
      self.open(now, promised => {
        about.contains(promised.from) || about.contains(promised.to)
      }),
    ),
    chats: FixedArray::from_array(chats),
    records,
  })
}

///|
/// The last line of `chat` a `reviewed` names; 0 for none.
fn Ledger::reviewed(self : Ledger, chat : @kith.Chat) -> Int32 {
  self.entries.fold(init=0, (last, entry) => {
    if entry.record.head is Reviewed(chat=read, seq~, ..) &&
      read == chat &&
      seq > last {
      seq
    } else {
      last
    }
  })
}

///|
/// The messages `wanted` takes, of the chats `by` collects or of all, the
/// newest first.
fn Ledger::messages(
  self : Ledger,
  by? : @kith.Id,
  wanted : (Message) -> Bool,
) -> FixedArray[@core.Heard] {
  let found = []
  for chat in self.chats {
    guard by is None || by == Some(chat.chat.by) else { continue }
    for message in chat.messages {
      if wanted(message) {
        found.push(message.heard(chat.chat))
      }
    }
  }
  found.sort_by((a, b) => {
    match b.at.lexical_compare(a.at) {
      0 => (b.chat, b.seq).compare((a.chat, a.seq))
      order => order
    }
  })
  FixedArray::from_array(found)
}

///|
/// The message of `chat` as an answer gives it.
fn Message::heard(self : Message, chat : @kith.Chat) -> @core.Heard {
  {
    source: "\{chat}/\{self.id}",
    chat: "\{chat}",
    seq: self.seq,
    at: self.at,
    sender: if self.sender_name == "" {
      self.sender
    } else {
      self.sender_name
    },
    kind: self.kind,
    text: self.text,
    files: self.files,
    transcripts: self.transcripts.map(transcript => transcript.text),
    recalled: self.recalled,
  }
}

///|
/// `search`: the journal's records, the raw messages and the wiki's lines that
/// hold `text`, whatever its case, at most `limit` of each: records and
/// messages the newest first, lines in the order of their pages.
pub fn Ledger::search(
  self : Ledger,
  text : String,
  limit : Int32,
) -> @core.Answer {
  let wanted = text.to_lower()
  let holds = (text : String) => text.to_lower().contains(wanted)
  let (records, total) = self.newest(limit, record => {
    holds(record.text()) ||
    record.lines.any(line => line is Quote(words) && holds(words))
  })
  let found = self.messages(message => {
    holds(message.text) ||
    message.transcripts.any(transcript => holds(transcript.text))
  })
  let lines = self.wiki_lines(wanted)
  Found(
    records~,
    messages=FixedArray::from_array(found.iter().take(limit).to_array()),
    wiki=FixedArray::from_iter(lines.iter().take(limit)),
    total=total + found.length() + lines.length(),
  )
}
