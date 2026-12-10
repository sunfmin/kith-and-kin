///|
/// Every fault of the ledger, in the order of its files and lines.
pub fn Ledger::faults(self : Ledger) -> Array[@core.Fault] {
  let faults = [..self.unread]
  self.check_names(faults)
  self.check_held(faults)
  self.check_sources(faults)
  self.check_promises(faults)
  self.check_stages(faults)
  self.check_fields(faults)
  self.check_collected(faults)
  faults.sort_by_key(fault => fault.at.map_or(("", 0), at => (at.file, at.line)))
  faults
}

///|
/// Rule 2: every member, person, company and deal named has a profile.
fn Ledger::check_names(self : Ledger, faults : Array[@core.Fault]) -> Unit {
  let kinds : Map[@kith.Id, Array[@kith.Kind]] = Map([])
  for entry in self.entries {
    if named(entry.record.head) is Some(id) {
      kinds.get_or_init(id, () => []).push(entry.record.head.kind())
    }
  }
  let writers : Map[String, Unit] = Map([])
  for entry in self.entries {
    let must = (id : @kith.Id, line, wanted : Array[@kith.Kind]) => {
      let held = kinds.get_or_default(id, [])
      guard !held.any(kind => wanted.contains(kind)) else { () }
      let what = wanted.map(kind => kind.word()).join(" or ")
      let message = match held {
        [kind, ..] => "`\{id}` is a \{kind.word()}, not a \{what}"
        [] => "no \{what} is `\{id}`"
      }
      let command = "\{@core.binary} \{wanted[0].word()} \{id} --name <name>"
      faults.push(
        fault(
          NoProfile,
          entry.path,
          line,
          message,
          "correct the id, or write the profile: `\{command}`",
          also=profile_path(wanted[0], id),
        ),
      )
    }
    // A journal's `by` is its file's member, which is asked for once a file.
    if entry.writer is Some(by) && !writers.contains(entry.path) {
      writers[entry.path] = ()
      must(by, entry.line, [Member])
    }
    match entry.record.head {
      Collect(chat~, ..) | Aside(chat~, ..) =>
        must(chat.by, entry.line, [Member])
      Talk(person~, ..) => must(person, entry.line, [Person])
      Fact(about~, ..) => must(about, entry.line, [Person, Company])
      Promise(from~, to~, ..) => {
        must(from, entry.line, [Person, Member])
        must(to, entry.line, [Person, Member])
      }
      Stage(deal~, ..) => must(deal, entry.line, [Deal])
      Set(about~, ..) => must(about, entry.line, [Person, Company, Deal])
      _ => ()
    }
    for i, line in entry.record.lines {
      if line is Field(name, value) && @kith.Id::parse(value) is Some(id) {
        match name {
          "company" => must(id, entry.line + i + 1, [Company])
          "person" => must(id, entry.line + i + 1, [Person])
          _ => ()
        }
      }
    }
  }
}

///|
/// Rule 2: what only one record may hold, two do not.
fn Ledger::check_held(self : Ledger, faults : Array[@core.Fault]) -> Unit {
  let held : Map[String, (String, Int32)] = Map([])
  for entry in self.entries {
    let hold = (key, line, what : String) => {
      match held.get(key) {
        None => held[key] = (entry.path, line)
        Some((path, at)) =>
          faults.push(
            fault(
              HeldTwice,
              entry.path,
              line,
              "\{what} is held at `\{path}:\{at}` already",
              "keep it in one of the two, and give the other its own",
              also=path,
            ),
          )
      }
    }
    let head = entry.record.head
    match head {
      Ledger | Store =>
        hold(head.kind().word(), entry.line, "the `\{head.kind().word()}`")
      Field(of_~, name~) =>
        hold("\{head}", entry.line, "the field `\{name}` of a \{of_.word()}")
      Member(id) | Person(id) | Company(id) | Deal(id) =>
        hold("id \{id}", entry.line, "the id `\{id}`")
      Promise(id~, ..) =>
        hold("promise \{id}", entry.line, "the promise `\{id}`")
      Collect(chat~, ..) | Aside(chat~, ..) =>
        hold("chat \{chat}", entry.line, "the chat `\{chat}`")
      _ => ()
    }
    for i, line in entry.record.lines {
      // One email or phone, of a member or a person, is one of them: an
      // email whatever its case, a phone whatever its `-`.
      let key = match line {
        Field("wechat" as name, value) => Some("\{name} \{value}")
        Field("email" as name, value) => Some("\{name} \{value.to_lower()}")
        Field("phone" as name, value) =>
          Some("\{name} \{value.replace_all(old="-", new="")}")
        _ => None
      }
      if (key, line) is (Some(key), Field(name, value)) {
        hold(key, entry.line + i + 1, "the \{name} `\{value}`")
      }
    }
  }
}

///|
/// Rule 3: a `source` is a message, a quotation is verbatim in one of its
/// record's, and a `reviewed` names a line there is.
fn Ledger::check_sources(self : Ledger, faults : Array[@core.Fault]) -> Unit {
  let messages : Map[String, Message] = Map([])
  let last : Map[@kith.Chat, Int32] = Map([])
  for chat in self.chats {
    last[chat.chat] = chat.last
    for message in chat.messages {
      messages["\{chat.chat}/\{message.id}"] = message
    }
  }
  self.check_wiki(messages, faults)
  for entry in self.entries {
    let lines = entry.record.lines
    let sources = [
      for line in lines if line is From(source) => messages.get("\{source}")
    ]
    for i, line in lines {
      let bad = (code, message, fix, also : String?) => {
        faults.push(
          fault(code, entry.path, entry.line + i + 1, message, fix, also?),
        )
      }
      match line {
        From(source) if !messages.contains("\{source}") =>
          bad(
            NoSource,
            "no message of the raw files is `\{source}`",
            "name the message by the `source` that `\{@core.binary} search <its words>` answers",
            Some(raw_path(source.chat)),
          )
        Quote(_) if sources.is_empty() =>
          bad(
            NoSource,
            "a quotation in a record with no source",
            "add the `source` it is quoted from, or say it in your own words, without `>`",
            None,
          )
        Quote(words) if !sources.any(source => source is None) &&
          !sources.any(source => source is Some(message) && message.holds(words)) =>
          bad(
            NotVerbatim,
            "`\{words}` is not in the words of a source of this record",
            "copy the words from the message as they are, or say it in your own, without `>`",
            None,
          )
        _ => ()
      }
    }
    if entry.record.head is Reviewed(chat~, seq~, ..) &&
      seq > last.get_or_default(chat, 0) {
      faults.push(
        fault(
          NoSource,
          entry.path,
          entry.line,
          "`\{chat}` has \{last.get_or_default(chat, 0)} lines, and this says it was read to \{seq}",
          "name the `seq` of the last line that was read",
          also=raw_path(chat),
        ),
      )
    }
  }
}

///|
/// Whether `words` are in the message, character for character: in its text,
/// or in a transcript of it.
fn Message::holds(self : Message, words : String) -> Bool {
  self.text.contains(words) ||
  self.transcripts.any(transcript => transcript.text.contains(words))
}

///|
/// Rule 4: a `done` or `drop` settles a promise that is open, not before its
/// day.
fn Ledger::check_promises(self : Ledger, faults : Array[@core.Fault]) -> Unit {
  let (made, settled) = self.settle()
  for entry in self.entries {
    guard entry.record.head is (Done(on~, id~) | Drop(on~, id~)) else {
      continue
    }
    let (message, also) = match (made.get(id), settled.get(id)) {
      (None, _) => ("no promise is `\{id}`", None)
      (Some(promise), first) => {
        let made = promise.record.head.on().unwrap()
        let open = first is Some(first) && first.when() == entry.when()
        guard !settles(open, on.since(made)) else { continue }
        if open {
          ("`\{id}` was made on \{made}, after this", Some(promise.path))
        } else {
          let first = first.unwrap()
          (
            "`\{id}` was settled already, at `\{first.path}:\{first.line}`",
            Some(first.path),
          )
        }
      }
    }
    faults.push(
      fault(
        NotOpen,
        entry.path,
        entry.line,
        message,
        "settle a promise that `\{@core.binary} promises` answers, on its day or later, or delete the record",
        also?,
      ),
    )
  }
}

///|
/// Each promise by its id, and the first record that settles each.
fn Ledger::settle(
  self : Ledger,
) -> (Map[@kith.PromiseId, Entry], Map[@kith.PromiseId, Entry]) {
  let made : Map[@kith.PromiseId, Entry] = Map([])
  let settled : Map[@kith.PromiseId, Entry] = Map([])
  for entry in self.entries {
    match entry.record.head {
      Promise(id~, ..) => made[id] = entry
      Done(id~, ..) | Drop(id~, ..) =>
        if !(settled.get(id) is Some(first) && first.when() < entry.when()) {
          settled[id] = entry
        }
      _ => ()
    }
  }
  (made, settled)
}

///|
/// Rule 5: a `stage` is one the configuration lists.
fn Ledger::check_stages(self : Ledger, faults : Array[@core.Fault]) -> Unit {
  let stages = self.config("stage")
  for entry in self.entries {
    if entry.record.head is Stage(stage~, ..) && !stages.contains(stage) {
      faults.push(
        fault(
          NoStage,
          entry.path,
          entry.line,
          "`\{stage}` is no stage of `\{config_path}`",
          "use one it lists (\{listed(stages)}), or add `stage \{stage}` to it",
          also=config_path,
        ),
      )
    }
  }
}

///|
/// Rule 6: a chat with raw files has a `collect`, and a group is collected by
/// one member.
fn Ledger::check_collected(self : Ledger, faults : Array[@core.Fault]) -> Unit {
  let collects : Map[@kith.Chat, Unit] = Map([])
  let groups : Map[String, Entry] = Map([])
  for entry in self.entries {
    guard entry.record.head is Collect(chat~, ..) else { continue }
    collects[chat] = ()
    guard chat.group() else { continue }
    match groups.get("\{chat.channel} \{chat.id}") {
      None => groups["\{chat.channel} \{chat.id}"] = entry
      Some(first) if first.path != entry.path =>
        faults.push(
          fault(
            GroupTwice,
            entry.path,
            entry.line,
            "the group `\{chat.id}` is collected at `\{first.path}:\{first.line}` already",
            "keep the `collect` of one of the two members",
            also=first.path,
          ),
        )
      _ => ()
    }
  }
  for chat in self.chats {
    if !collects.contains(chat.chat) {
      let { channel, by, id, } = chat.chat
      faults.push(
        fault(
          NotCollected,
          chat.path,
          1,
          "`\{chat.chat}` has raw files and no `collect`",
          "`\{by}` registers it, `\{@core.binary} collect \{channel} \{id} --from <date>`, or delete the files before they are synced",
          also=profile_path(Member, by),
        ),
      )
    }
  }
}
