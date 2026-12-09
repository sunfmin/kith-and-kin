// The one place that builds `wxread`'s command lines. It reads its keys and
// WeChat's directory from the environment, which is passed on as it is; no
// command that answers every chat's messages (`watch`, `search`) is run.

///|
/// The variable that names the member's account, where several are logged in.
pub let account_variable : String = "KITH_WECHAT_ACCOUNT"

///|
/// What `wxread` answers `args`; stops with what it said when it fails.
async fn wxread(args : Array[String], account~ : Bool = true) -> Json {
  let args = match @env.get_env_var(account_variable) {
    Some(id) if account && id != "" => [..args, "--account", id]
    _ => args
  }
  let ran = run("wxread", args) catch {
    error if @async.is_being_cancelled() => raise error
    error =>
      stop(
        NoWxread,
        "wxread does not run: \{error}",
        "run `brew install sunfmin/tap/wxread`, then `\{@core.binary} doctor`",
      )
  }
  let failed = fn(why : String) -> Json raise Stop {
    stop(
      WxreadFailed,
      "`wxread \{args[0]}` failed: \{why}",
      "do what it says, then run this again",
    )
  }
  let answer = @json.parse(ran.out) catch {
    _ => return failed("exit \{ran.code}, \{ran.err.trim()}")
  }
  match answer {
    { "error": String(error), .. } => failed(error)
    answer if ran.code != 0 => failed(answer.stringify())
    answer => answer
  }
}

///|
/// What `read` reads of an answer of `wxread`'s; stops when it cannot.
fn[T] reading(read : () -> T raise @wechat.Unread) -> T raise Stop {
  read() catch {
    Unread(why) =>
      stop(
        WxreadFailed,
        why,
        "run `brew upgrade sunfmin/tap/wxread sunfmin/tap/\{@core.binary}`, then run this again",
      )
  }
}

///|
/// A page of the chat's messages sent in `span`, the oldest first.
async fn wechat_messages(
  chat : String,
  span : @ledger.Span,
  cursor : String?,
) -> @wechat.Page[@wechat.Message] {
  let args = [
    "messages",
    "--chat",
    chat,
    "--oldest-first",
    "--from",
    span.from,
    ..option("--to", span.to),
    ..option("--cursor", cursor),
  ]
  let answer = wxread(args)
  reading(() => @wechat.messages(answer))
}

///|
fn option(name : String, value : String?) -> Array[String] {
  value.map_or([], value => [name, value])
}

///|
/// Writes a file of a message of `chat` at `out`, a voice message's as a WAV
/// (or as WeChat keeps it when `wxread` cannot decode it as SILK), and answers
/// its content type; none when WeChat does not hold it.
async fn wechat_file(
  chat : String,
  file : @wechat.File,
  out : String,
) -> String? {
  if file.voice {
    let decoded = try {
      wxread(["voice", file.id, "--chat", chat, "--out", out]) |> ignore
      true
    } catch {
      Stop(Refused(error~, faults~)) if faults[0].code is WxreadFailed &&
        error.contains("--raw") => false
      error => raise error
    }
    if decoded {
      return Some("audio/wav")
    }
    wxread(["voice", file.id, "--chat", chat, "--raw", "--out", out]) |> ignore
    return Some(raw_voice_type(out))
  }
  match wxread(["file", "get", file.id, "--out", out]) {
    // What is at `out` then is a thumbnail, or nothing.
    { "missing": true, .. } => None
    { "content_type": String(content_type), .. } => Some(content_type)
    answer =>
      stop(
        WxreadFailed,
        "`wxread file get` answered `\{answer.stringify()}`",
        "run `brew upgrade sunfmin/tap/\{@core.binary}`, then run this again",
      )
  }
}

///|
/// The content type of a raw voice file written by `wxread voice --raw`, by its
/// leading bytes.
async fn raw_voice_type(path : String) -> String {
  let bytes = @fs.read_binary(path) catch {
    _ => return "application/octet-stream"
  }
  if bytes[:].has_prefix(b"#!OPUS_RAW_V1") {
    "audio/opus"
  } else if bytes[:].has_prefix(b"#!SILK_V3") ||
    bytes[:].has_prefix(b"\x02#!SILK_V3") {
    "audio/silk"
  } else {
    "application/octet-stream"
  }
}

///|
/// `candidates`: the `limit` chats active last that nobody need register
/// again, read from WeChat's list alone.
async fn candidates(dir : String?, limit : Int32) -> @core.Answer {
  let git = Git::at(root(dir))
  let ledger = @ledger.Ledger::read(files(git.root, _ => false))
  let who = writer(git, ledger)
  let registered = ledger.registered().map(one => one.chat)
  // A group is collected by one member, whoever it is.
  let taken = (id : String) => {
    registered.any(chat => {
      chat.channel == "wechat" &&
      chat.id == id &&
      (chat.by == who || chat.group())
    })
  }
  let found : Array[@core.Candidate] = []
  let mut cursor = None
  while true {
    let answer = wxread(["chats", ..option("--cursor", cursor)])
    let page = reading(() => @wechat.chats(answer))
    for chat in page.items {
      if !chat.folder && !taken(chat.id) && found.length() < limit {
        found.push({ chat: chat.id, name: chat.name, })
      }
    }
    cursor = page.next
    if cursor is None || found.length() == limit {
      break
    }
  }
  Candidates(FixedArray::from_array(found))
}

///|
/// What keeps this machine from reading WeChat: `wxread`'s own findings, and
/// an account that is not chosen where there are several.
async fn wechat_findings() -> Array[@core.Finding] {
  let answer = wxread(["doctor"], account=false)
  let (findings, accounts) = reading(() => @wechat.doctor(answer))
  let chosen = @env.get_env_var(account_variable).unwrap_or("")
  let names = accounts.map(id => "`\{id}`").join(", ")
  let fix = "set `\{account_variable}` to the one whose chats you collect"
  if chosen == "" && accounts.length() > 1 {
    findings.push({
      finding: "several WeChat accounts are logged in here: \{names}",
      fix,
    })
  } else if chosen != "" && !accounts.is_empty() && !accounts.contains(chosen) {
    findings.push({
      finding: "`\{account_variable}` is `\{chosen}`, and the accounts here are \{names}",
      fix,
    })
  }
  findings
}
