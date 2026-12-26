///|
/// Prints `answer` and exits with its code.
fn finish(answer : @core.Answer) -> Unit {
  @output.words(printed(answer))
  exit(answer)
}

///|
/// `answer` as this run prints it: in words, or its one JSON object when
/// its arguments ask for JSON.
fn printed(answer : @core.Answer) -> String {
  if manual().json(@env.args()[1:].to_owned()) {
    ToJson::to_json(answer).stringify()
  } else {
    answer.words()
  }
}

///|
/// Exits with `answer`'s code, once it is printed.
fn exit(answer : @core.Answer) -> Unit {
  let code = answer.exit_code().get()
  if code != 0 {
    @env.exit(code)
  }
}

///|
/// Answers `help`: the index with no topic, else the topic, `all` the whole
/// manual.
fn help(manual : @help.Help[Command], args : @argparse.Matches) -> Unit {
  let topic = value(args, "topic")
  let answer = try {
    if topic == "" {
      manual.index()
    } else {
      manual.topic_help(topic)
    }
  } catch {
    Faults(faults) => return finish(@core.Answer::usage(faults.join("; ")))
  }
  @output.markdown(answer)
}

///|
/// Entry point: parse argv into a `Request`, carry it to `handle`, print its
/// `Answer` with the exit code it derives.
async fn main {
  let argv = @env.args()[1:].to_owned()
  if argv == ["--version"] {
    @output.markdown("\{@core.binary} \{version}")
    return
  }
  let manual = manual()
  match manual.parse(argv, env=@env.get_env_vars()) {
    Answer(text) => @output.markdown(text)
    Refused(why) => finish(@core.Answer::usage(why))
    Run(Help, args) => help(manual, args)
    Run(command, args) => {
      let request = request(command, args) catch {
        Usage(why) => return finish(@core.Answer::usage(why))
        error => raise error
      }
      finish(@service.handle(request, dir=optional(args, "dir").value))
    }
  }
}

///|
/// What is wrong with arguments the parser took.
suberror Usage {
  Usage(String)
}

///|
/// The text an option was given, stdin's for `-`.
async fn said(args : @argparse.Matches) -> String {
  match value(args, "text") {
    "-" =>
      @utf8.decode(@stdio.stdin.read_all()) catch {
        _ => raise Usage("stdin is not UTF-8 text")
      }
    text => text
  }
}

///|
/// The request a command and its arguments make. It reads stdin for a text
/// given as `-`.
async fn request(command : Command, args : @argparse.Matches) -> @core.Request {
  let one = name => value(args, name)
  let dry_run = args.flags.get_or_default("dry-run", false)
  let profile = (kind : @kith.Kind) => {
    let fields : Array[@core.Given] = []
    for field in kind.fields() {
      for value in all(args, field.name) {
        fields.push({ field: field.name, value, })
      }
    }
    @core.Request::Write(
      Profile(
        kind=kind.word(),
        id=one("id"),
        fields=FixedArray::from_array(fields),
      ),
      dry_run~,
    )
  }
  let journal = async fn(kind : @kith.Kind, words : Array[String]) {
    let said : @core.Said = {
      date: optional(args, "date"),
      text: said(args),
      quote: FixedArray::from_array(all(args, "quote")),
      source: FixedArray::from_array(all(args, "source")),
    }
    @core.Request::Write(
      Journal(kind=kind.word(), words=FixedArray::from_array(words), said~),
      dry_run~,
    )
  }
  match command {
    Doctor | Help => Doctor
    Init => Init(stages=FixedArray::from_array(all(args, "stage")), dry_run~)
    Member => profile(Member)
    Person => profile(Person)
    Company => profile(Company)
    Deal => profile(Deal)
    Collect =>
      Write(
        Collect(
          channel=one("channel"),
          chat=one("chat"),
          by=optional(args, "by"),
          from=required(args, "from"),
          until=optional(args, "until"),
        ),
        dry_run~,
      )
    Aside =>
      Write(
        Aside(
          channel=one("channel"),
          chat=one("chat"),
          until=optional(args, "until"),
        ),
        dry_run~,
      )
    Talk => journal(Talk, [one("person")])
    Fact => journal(Fact, [one("about")])
    Promise => journal(Promise, [one("from"), one("to"), ..all(args, "due")])
    Done => journal(Done, [one("promise")])
    Drop => journal(Drop, [one("promise")])
    Stage => journal(Stage, [one("deal"), one("stage")])
    Set => {
      required(args, "value") |> ignore
      journal(Set, [one("id"), one("field"), ..all(args, "value")])
    }
    Reviewed => journal(Reviewed, [one("chat"), one("seq")])
    Show => Show(id=one("id"), limit=number(args, "limit"))
    List =>
      List(
        kind=one("kind"),
        stage=optional(args, "stage"),
        fields=FixedArray::from_array(
          [
            for text in all(args, "field") => {
              guard text.split_once("=") is Some((field, value)) && value != "" else {
                raise Usage("`--field` takes `<name>=<value>`, not `\{text}`")
              }
              { field: field.to_owned(), value: value.to_owned(), }
            }
          ],
        ),
      )
    Promises =>
      Promises(
        overdue=args.flags.get_or_default("overdue", false),
        by=optional(args, "member"),
        date=optional(args, "date"),
      )
    Quiet => Quiet(days=number(args, "days"), date=optional(args, "date"))
    Search =>
      if one("text") == "" {
        raise Usage("`search` takes a text to find")
      } else {
        Search(text=one("text"), limit=number(args, "limit"))
      }
    Fetch =>
      Fetch(
        again=number(args, "again"),
        whole=args.flags.get_or_default("whole", false),
        dry_run~,
      )
    Candidates => Candidates(limit=number(args, "limit"))
    Glance => Glance(chat=one("chat"))
    Wait =>
      Wait(
        still=number(args, "still"),
        timeout=number(args, "timeout"),
        next=one("next"),
      )
    Missing => Missing
    File =>
      File(
        source=one("source"),
        file=optional(args, "file"),
        out=required(args, "out"),
        raw=args.flags.get_or_default("raw", false),
      )
    Offload => Offload(dry_run~)
    Untranscribed => Untranscribed
    Transcript => {
      let by = required(args, "by")
      let text = said(args).trim().to_owned()
      if text == "" {
        raise Usage("`--text` is required, and not blank")
      }
      Transcript(source=one("source"), text~, by~, dry_run~)
    }
    Pending => Pending(chat=optional(args, "chat"), limit=number(args, "limit"))
    Check => Check
    Fmt => Fmt(dry_run~)
    Sync => Sync(dry_run~)
    Restore =>
      Restore(
        file=one("file"),
        from=required(args, "from"),
        to=required(args, "to"),
        dry_run~,
      )
  }
}

///|
/// Every value an argument was given, in order.
fn all(args : @argparse.Matches, name : String) -> Array[String] {
  args.values.get_or_default(name, [])
}

///|
/// The one value an argument was given; empty when it was given none.
fn value(args : @argparse.Matches, name : String) -> String {
  all(args, name).get(0).unwrap_or("")
}

///|
/// The value of an option that may be left out, an empty one being none.
fn optional(args : @argparse.Matches, name : String) -> @core.Optional[String] {
  { value: all(args, name).get(0).filter(value => value != ""), }
}

///|
fn required(args : @argparse.Matches, name : String) -> String raise Usage {
  match value(args, name) {
    "" => raise Usage("`--\{name}` is required")
    value => value
  }
}

///|
/// The number an option was given, at least 1.
fn number(args : @argparse.Matches, name : String) -> Int32 raise Usage {
  let text = value(args, name)
  let number = @string.parse_int(text) catch { _ => 0 }
  if number < 1 {
    raise Usage("`--\{name}` takes a whole number from 1, not `\{text}`")
  }
  number
}
