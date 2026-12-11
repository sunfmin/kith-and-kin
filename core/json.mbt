///|
pub impl[T : ToJson] ToJson for Optional[T] with fn to_json(self) {
  match self.value {
    Some(value) => ToJson::to_json(value)
    None => Json::null()
  }
}

///|
pub impl[T : @json.FromJson] @json.FromJson for Optional[T] with fn from_json(
  json,
  path,
) {
  match json {
    Null => { value: None, }
    json => { value: Some(@json.from_json(json, path~)), }
  }
}

///|
/// The fields of the object `json` is.
fn fields(
  json : Json,
  path : @json.JsonPath,
) -> Map[String, Json] raise @json.JsonDecodeError {
  guard json is Object(object) else { raise path.error("not an object") }
  object
}

///|
/// The field `name` of `object`, read; a missing one reads as `null`, which
/// only an `Optional` takes.
fn[T : @json.FromJson] read(
  object : Map[String, Json],
  path : @json.JsonPath,
  name : String,
) -> T raise @json.JsonDecodeError {
  @json.from_json(
    object.get(name).unwrap_or(Json::null()),
    path=path.add_key(name),
  )
}

///|
/// The command's name in snake case under `command`, its fields beside it.
pub impl ToJson for Request with fn to_json(self) {
  match self {
    Doctor => { "command": "doctor" }
    Init(stages~, dry_run~) =>
      { "command": "init", "stages": stages, "dry_run": dry_run }
    Write(Profile(kind~, id~, fields~), dry_run~) =>
      { "command": kind, "id": id, "fields": fields, "dry_run": dry_run }
    Write(Collect(channel~, chat~, by~, from~, until~), dry_run~) =>
      {
        "command": "collect",
        "channel": channel,
        "chat": chat,
        "by": by,
        "from": from,
        "until": until,
        "dry_run": dry_run,
      }
    Write(Aside(channel~, chat~, until~), dry_run~) =>
      {
        "command": "aside",
        "channel": channel,
        "chat": chat,
        "until": until,
        "dry_run": dry_run,
      }
    Write(Journal(kind~, words~, said~), dry_run~) =>
      { "command": kind, "words": words, "said": said, "dry_run": dry_run }
    Fmt(dry_run~) => { "command": "fmt", "dry_run": dry_run }
    Restore(file~, from~, to~, dry_run~) =>
      {
        "command": "restore",
        "file": file,
        "from": from,
        "to": to,
        "dry_run": dry_run,
      }
    Check => { "command": "check" }
    Sync(dry_run~) => { "command": "sync", "dry_run": dry_run }
    Show(id~, limit~) => { "command": "show", "id": id, "limit": limit }
    List(kind~, stage~, fields~) =>
      { "command": "list", "kind": kind, "stage": stage, "fields": fields }
    Promises(overdue~, by~, date~) =>
      { "command": "promises", "overdue": overdue, "by": by, "date": date }
    Quiet(days~, date~) => { "command": "quiet", "days": days, "date": date }
    Search(text~, limit~) =>
      { "command": "search", "text": text, "limit": limit }
    Fetch(again~, whole~, dry_run~) =>
      { "command": "fetch", "again": again, "whole": whole, "dry_run": dry_run }
    Candidates(limit~) => { "command": "candidates", "limit": limit }
    Glance(chat~) => { "command": "glance", "chat": chat }
    Wait(still~, timeout~, next~) =>
      { "command": "wait", "still": still, "timeout": timeout, "next": next }
    Missing => { "command": "missing" }
    Offload(dry_run~) => { "command": "offload", "dry_run": dry_run }
    File(source~, file~, out~, raw~) =>
      {
        "command": "file",
        "source": source,
        "file": file,
        "out": out,
        "raw": raw,
      }
    Untranscribed => { "command": "untranscribed" }
    Transcript(source~, text~, by~, dry_run~) =>
      {
        "command": "transcript",
        "source": source,
        "text": text,
        "by": by,
        "dry_run": dry_run,
      }
    Pending(chat~, limit~) =>
      { "command": "pending", "chat": chat, "limit": limit }
  }
}

///|
pub impl @json.FromJson for Request with fn from_json(json, path) {
  let given = fields(json, path)
  let command : String = read(given, path, "command")
  match command {
    "doctor" => Doctor
    "init" =>
      Init(
        stages=read(given, path, "stages"),
        dry_run=read(given, path, "dry_run"),
      )
    "member" | "person" | "company" | "deal" =>
      Write(
        Profile(
          kind=command,
          id=read(given, path, "id"),
          fields=read(given, path, "fields"),
        ),
        dry_run=read(given, path, "dry_run"),
      )
    "collect" =>
      Write(
        Collect(
          channel=read(given, path, "channel"),
          chat=read(given, path, "chat"),
          by=read(given, path, "by"),
          from=read(given, path, "from"),
          until=read(given, path, "until"),
        ),
        dry_run=read(given, path, "dry_run"),
      )
    "aside" =>
      Write(
        Aside(
          channel=read(given, path, "channel"),
          chat=read(given, path, "chat"),
          until=read(given, path, "until"),
        ),
        dry_run=read(given, path, "dry_run"),
      )
    "talk"
    | "fact"
    | "promise"
    | "done"
    | "drop"
    | "stage"
    | "set"
    | "reviewed" =>
      Write(
        Journal(
          kind=command,
          words=read(given, path, "words"),
          said=read(given, path, "said"),
        ),
        dry_run=read(given, path, "dry_run"),
      )
    "fmt" => Fmt(dry_run=read(given, path, "dry_run"))
    "restore" =>
      Restore(
        file=read(given, path, "file"),
        from=read(given, path, "from"),
        to=read(given, path, "to"),
        dry_run=read(given, path, "dry_run"),
      )
    "check" => Check
    "sync" => Sync(dry_run=read(given, path, "dry_run"))
    "show" => Show(id=read(given, path, "id"), limit=read(given, path, "limit"))
    "list" =>
      List(
        kind=read(given, path, "kind"),
        stage=read(given, path, "stage"),
        fields=read(given, path, "fields"),
      )
    "promises" =>
      Promises(
        overdue=read(given, path, "overdue"),
        by=read(given, path, "by"),
        date=read(given, path, "date"),
      )
    "quiet" =>
      Quiet(days=read(given, path, "days"), date=read(given, path, "date"))
    "search" =>
      Search(text=read(given, path, "text"), limit=read(given, path, "limit"))
    "fetch" =>
      Fetch(
        again=read(given, path, "again"),
        whole=read(given, path, "whole"),
        dry_run=read(given, path, "dry_run"),
      )
    "candidates" => Candidates(limit=read(given, path, "limit"))
    "glance" => Glance(chat=read(given, path, "chat"))
    "wait" =>
      Wait(
        still=read(given, path, "still"),
        timeout=read(given, path, "timeout"),
        next=read(given, path, "next"),
      )
    "missing" => Missing
    "offload" => Offload(dry_run=read(given, path, "dry_run"))
    "file" =>
      File(
        source=read(given, path, "source"),
        file=read(given, path, "file"),
        out=read(given, path, "out"),
        raw=read(given, path, "raw"),
      )
    "untranscribed" => Untranscribed
    "transcript" =>
      Transcript(
        source=read(given, path, "source"),
        text=read(given, path, "text"),
        by=read(given, path, "by"),
        dry_run=read(given, path, "dry_run"),
      )
    "pending" =>
      Pending(chat=read(given, path, "chat"), limit=read(given, path, "limit"))
    _ => raise path.error("no command `\{command}`")
  }
}

///|
pub impl ToJson for Refusal with fn to_json(self) {
  Json::string(@help.Table::code(self))
}

///|
pub impl @json.FromJson for Refusal with fn from_json(json, path) {
  guard json is String(code) else { raise path.error("a code is a string") }
  match
    Refusal::all().search_by(refusal => @help.Table::code(refusal) == code) {
    Some(i) => Refusal::all()[i]
    None => raise path.error("no refusal `\{code}`")
  }
}

///|
/// `{"code", "message", "fix"}`, and for a fault of a file `file` and `line`,
/// with `also` and `commit` where there is one.
pub impl ToJson for Fault with fn to_json(self) {
  let object : Map[String, Json] = {
    "code": ToJson::to_json(self.code),
    "message": ToJson::to_json(self.message),
    "fix": ToJson::to_json(self.fix),
  }
  if self.at is Some(at) {
    object["file"] = ToJson::to_json(at.file)
    object["line"] = ToJson::to_json(at.line)
    if at.also is Some(also) {
      object["also"] = ToJson::to_json(also)
    }
    if at.commit is Some(commit) {
      object["commit"] = ToJson::to_json(commit)
    }
  }
  Json::object(object)
}

///|
pub impl @json.FromJson for Fault with fn from_json(json, path) {
  let given = fields(json, path)
  let file : Optional[String] = read(given, path, "file")
  let also : Optional[String] = read(given, path, "also")
  let commit : Optional[String] = read(given, path, "commit")
  {
    code: read(given, path, "code"),
    message: read(given, path, "message"),
    fix: read(given, path, "fix"),
    at: match file.value {
      Some(file) =>
        Some({
          file,
          line: read(given, path, "line"),
          also: also.value,
          commit: commit.value,
        })
      None => None
    },
  }
}

///|
/// `object`, which no command of the tool takes back once it `changed`.
fn irreversible(
  object : Map[String, Json],
  changed : Bool,
  why : String,
) -> Json {
  if changed {
    object["undo"] = Json::null()
    object["irreversible"] = Json::string(why)
  }
  Json::object(object)
}

///|
/// Why no command takes a raw line back.
let only_grows : String = "a raw file only grows: a line added is there for good"

///|
/// An answer prints its fields alone, with no tag naming it.
pub impl ToJson for Answer with fn to_json(self) {
  match self {
    Doctor(ledger~, who~, keys~, findings~) =>
      {
        "ledger": ledger,
        "member": who,
        "wxread_keys": keys,
        "findings": findings,
      }
    Wrote(files~, record~, undo~, readers~) => {
      let object : Map[String, Json] = {
        "changed": ToJson::to_json(files.length() > 0),
        "files": ToJson::to_json(files),
        "record": ToJson::to_json(record),
      }
      if files.length() > 0 {
        object["undo"] = ToJson::to_json(undo)
      }
      if readers.value is Some(readers) {
        object["readers"] = Json::string(readers)
      }
      Json::object(object)
    }
    Made(ledger~, files~) =>
      irreversible(
        {
          "changed": ToJson::to_json(files.length() > 0),
          "ledger": ToJson::to_json(ledger),
          "made": ToJson::to_json(files),
        },
        files.length() > 0,
        "no command removes a ledger: delete what `made` names in it",
      )
    Checked(records~, messages~) =>
      { "checked": { "records": records, "messages": messages } }
    Synced(files~, pulled~, pushed~, left~) =>
      irreversible(
        {
          "changed": ToJson::to_json(pushed > 0),
          "committed": ToJson::to_json(files),
          "pulled": ToJson::to_json(pulled),
          "pushed": ToJson::to_json(pushed),
          "left": ToJson::to_json(left),
        },
        pushed > 0,
        "what was pushed is in every clone that pulls it",
      )
    Shown(shown) => ToJson::to_json(shown)
    Listed(listed) => { "listed": listed }
    Promises(promises) => { "promises": promises }
    Quiet(quiet) => { "quiet": quiet }
    Found(records~, messages~, wiki~, total~) =>
      { "records": records, "messages": messages, "wiki": wiki, "total": total }
    Fetched(chats~, failed~, wiki~) => {
      let changed = chats.any(chat => chat.lines > 0)
      irreversible(
        {
          "changed": ToJson::to_json(changed),
          "chats": ToJson::to_json(chats),
          "failed": ToJson::to_json(failed),
          "wiki_opportunities": ToJson::to_json(wiki),
        },
        changed,
        only_grows,
      )
    }
    Candidates(candidates) => { "candidates": candidates }
    Glanced(chat~, messages) => { "chat": chat, "glance": messages }
    Woke(Chat(pending, left~), next~) =>
      { "woke": "chat", "pending": [pending], "left": left, "next": next }
    Woke(Reminder(promised), next~) =>
      { "woke": "reminder", "promises": [promised], "next": next }
    Woke(Candidate(candidate), next~) =>
      { "woke": "candidate", "candidates": [candidate], "next": next }
    Woke(Nothing, next~) => { "woke": "nothing", "next": next }
    Missing(missing~, waiting~) => { "missing": missing, "waiting": waiting }
    Offloaded(files) =>
      irreversible(
        {
          "changed": ToJson::to_json(files.length() > 0),
          "moved": ToJson::to_json(files),
        },
        files.length() > 0,
        "no command moves a file back into git: `\{binary} file` writes one from the store",
      )
    File(path~, file, content_type~) =>
      {
        "path": path,
        "sha256": file.sha256,
        "size": file.size,
        "content_type": content_type,
        "raw_content_type": file.content_type,
        "name": file.name,
      }
    Untranscribed(messages) => { "untranscribed": messages }
    Transcribed(file) =>
      irreversible(
        {
          "changed": ToJson::to_json(file.value is Some(_)),
          "added_to": ToJson::to_json(file),
        },
        file.value is Some(_),
        only_grows,
      )
    Pending(pending, left~, wiki~) =>
      { "pending": pending, "left": left, "wiki_opportunities": wiki }
    Refused(error~, faults~) => { "error": error, "faults": faults }
  }
}

///|
/// Reads the variant whose own field is there.
pub impl @json.FromJson for Answer with fn from_json(json, path) {
  let given = fields(json, path)
  let has = name => given.contains(name)
  if has("error") {
    Refused(
      error=read(given, path, "error"),
      faults=read(given, path, "faults"),
    )
  } else if has("woke") {
    let next : String = read(given, path, "next")
    let woke : String = read(given, path, "woke")
    let found : Woke = match woke {
      "chat" => {
        let one : FixedArray[Pending] = read(given, path, "pending")
        Chat(one[0], left=read(given, path, "left"))
      }
      "reminder" => {
        let one : FixedArray[Promised] = read(given, path, "promises")
        Reminder(one[0])
      }
      "candidate" => {
        let one : FixedArray[Candidate] = read(given, path, "candidates")
        Candidate(one[0])
      }
      _ => Nothing
    }
    Woke(found, next~)
  } else if has("glance") {
    Glanced(chat=read(given, path, "chat"), read(given, path, "glance"))
  } else if has("findings") {
    Doctor(
      ledger=read(given, path, "ledger"),
      who=read(given, path, "member"),
      keys=read(given, path, "wxread_keys"),
      findings=read(given, path, "findings"),
    )
  } else if has("files") {
    let undo : Optional[FixedArray[String]] = read(given, path, "undo")
    Wrote(
      files=read(given, path, "files"),
      record=read(given, path, "record"),
      undo=undo.value.unwrap_or([]),
      readers=read(given, path, "readers"),
    )
  } else if has("made") {
    Made(ledger=read(given, path, "ledger"), files=read(given, path, "made"))
  } else if has("checked") {
    let counts = fields(read(given, path, "checked"), path)
    Checked(
      records=read(counts, path, "records"),
      messages=read(counts, path, "messages"),
    )
  } else if has("pushed") {
    Synced(
      files=read(given, path, "committed"),
      pulled=read(given, path, "pulled"),
      pushed=read(given, path, "pushed"),
      left=read(given, path, "left"),
    )
  } else if has("failed") {
    Fetched(
      chats=read(given, path, "chats"),
      failed=read(given, path, "failed"),
      wiki=read(given, path, "wiki_opportunities"),
    )
  } else if has("candidates") {
    Candidates(read(given, path, "candidates"))
  } else if has("waiting") {
    Missing(
      missing=read(given, path, "missing"),
      waiting=read(given, path, "waiting"),
    )
  } else if has("moved") {
    Offloaded(read(given, path, "moved"))
  } else if has("path") {
    let kept : Kept = @json.from_json(json, path~)
    File(
      path=read(given, path, "path"),
      { ..kept, content_type: read(given, path, "raw_content_type"), },
      content_type=kept.content_type,
    )
  } else if has("untranscribed") {
    Untranscribed(read(given, path, "untranscribed"))
  } else if has("added_to") {
    Transcribed(read(given, path, "added_to"))
  } else if has("pending") {
    Pending(
      read(given, path, "pending"),
      left=read(given, path, "left"),
      wiki=read(given, path, "wiki_opportunities"),
    )
  } else if has("id") {
    Shown(@json.from_json(json, path~))
  } else if has("listed") {
    Listed(read(given, path, "listed"))
  } else if has("promises") {
    Promises(read(given, path, "promises"))
  } else if has("quiet") {
    Quiet(read(given, path, "quiet"))
  } else if has("total") {
    Found(
      records=read(given, path, "records"),
      messages=read(given, path, "messages"),
      wiki=read(given, path, "wiki"),
      total=read(given, path, "total"),
    )
  } else {
    raise path.error("no answer has these fields")
  }
}
