// The one place that builds `wxread`'s command lines. It reads its keys and
// WeChat's directory from the environment, which is passed on as it is, or its
// keys from the file `WXREAD_KEYS_FILE` names, passed as `--keys`; no
// command that answers every chat's messages (`watch`, `search`) is run. What
// reads a chat that is not registered is `glance` alone.

///|
/// The variable that names the member's account, where several are logged in.
pub let account_variable : String = "KITH_WECHAT_ACCOUNT"

///|
/// The variable that names the file of `wxread`'s keys, passed on as `--keys`
/// in place of the keys themselves in `WXREAD_KEYS`.
pub let keys_file_variable : String = "WXREAD_KEYS_FILE"

///|
/// Where `wxread` is told to take its keys from: the variable that names the
/// file, or the one that holds them; none when neither is set.
fn keys_source() -> String? {
  for variable in [keys_file_variable, "WXREAD_KEYS"] {
    if @env.get_env_var(variable) is Some(value) && value != "" {
      return Some(variable)
    }
  }
  None
}

///|
/// The first release of `wxread` that knows every option passed to it here:
/// `voice --format mp3` is the newest.
pub let wxread_release : String = "0.1.21"

///|
/// What `wxread` answers `args`; stops with what it said when it fails, or when
/// it did not answer `within` so many seconds.
async fn wxread(
  args : Array[String],
  account~ : Bool = true,
  within? : Int32,
) -> Json {
  let args = match @env.get_env_var(account_variable) {
    Some(id) if account && id != "" => [..args, "--account", id]
    _ => args
  }
  let args = match @env.get_env_var(keys_file_variable) {
    Some(file) if file != "" => [..args, "--keys", file]
    _ => args
  }
  let ask = () => run("wxread", args)
  let ran = try {
    match within {
      None => Some(ask())
      Some(seconds) => @async.with_timeout_opt(seconds * 1000, ask)
    }
  } catch {
    error if @async.is_being_cancelled() => raise error
    error =>
      stop(
        NoWxread,
        "wxread does not run: \{error}",
        "run `brew install sunfmin/tap/wxread`, then `\{@core.binary} doctor`",
      )
  }
  guard ran is Some(ran) else {
    stop(
      WxreadFailed,
      "`wxread \{args[0]}` did not answer in \{within.unwrap_or(0)} seconds",
      "run `wxread doctor`, do what it says, then run this again",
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
    { "error": String(error), .. } if error.has_prefix("unexpected argument") =>
      stop(
        WxreadFailed,
        "the `wxread` here is older than \{wxread_release}, which `\{@core.binary}` needs (run `brew upgrade sunfmin/tap/wxread`): \{error}",
        "run `brew upgrade sunfmin/tap/wxread`, then run this again",
      )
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
/// A page of WeChat's list of chats, the newest first, and the answer it was
/// read from, which names the account. No message database is opened for it.
async fn wechat_chats(
  cursor : String?,
  within? : Int32,
) -> (@wechat.Page[@wechat.Chat], Json) {
  let args = ["chats", "--no-recent", ..option("--cursor", cursor)]
  let answer = wxread(args, within?)
  (reading(() => @wechat.chats(answer)), answer)
}

///|
/// A page of the chat's messages sent in `span`, the oldest first.
async fn wechat_messages(
  chat : String,
  span : @ledger.Span,
  cursor : String?,
  within : Int32?,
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
  let answer = wxread(args, within?)
  reading(() => @wechat.messages(answer))
}

///|
fn option(name : String, value : String?) -> Array[String] {
  value.map_or([], value => [name, value])
}

///|
/// Writes a file of a message of `chat` at `out`, a voice message's as an MP3
/// (or as WeChat keeps it when `wxread` cannot decode it), and answers its
/// content type; none when WeChat does not hold it.
async fn wechat_file(
  chat : String,
  file : @wechat.File,
  out : String,
) -> String? {
  if file.voice {
    let decoded = try {
      wxread(["voice", file.id, "--chat", chat, "--format", "mp3", "--out", out])
      |> ignore
      true
    } catch {
      Stop(Refused(error~, faults~)) if faults[0].code is WxreadFailed &&
        error.contains("--raw") => false
      error => raise error
    }
    if decoded {
      return Some("audio/mpeg")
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
/// Whether `claim` keeps `chat` from being suggested for its last message, where
/// clocks are `zone` ahead of UTC.
fn claimed(claim : @ledger.Claim?, chat : @wechat.Chat, zone : Int32) -> Bool {
  let last = @kith.instant(chat.last).map_or(0L, at => at.1)
  claim is Some(claim) && claim.holds(@kith.Now::at(last, zone~).day)
}

///|
/// `candidates`: the `limit` chats active last that nobody registered or set
/// aside, read from WeChat's list alone.
async fn candidates(dir : String?, limit : Int32) -> @core.Answer {
  let git = Git::at(root(dir))
  let ledger = @ledger.Ledger::read(files(git.root, _ => false))
  let claims = ledger.claims(writer(git, ledger))
  let zone = zone()
  let found : Array[@core.Candidate] = []
  let mut cursor = None
  while true {
    let (page, _) = wechat_chats(cursor)
    for chat in page.items {
      if !claimed(claims.get(chat.id), chat, zone) && found.length() < limit {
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
/// How many messages of a chat that is not registered are read to judge it.
pub let glimpses : Int32 = 10

///|
/// `glance`: the latest messages of one chat that is not registered, the oldest
/// first. They go into the answer and nowhere else.
async fn glance(dir : String?, chat : String) -> @core.Answer {
  let git = Git::at(root(dir))
  let ledger = @ledger.Ledger::read(files(git.root, _ => false))
  let who = writer(git, ledger)
  if !ledger.suggests() {
    stop(
      NoSuggest,
      "`\{@ledger.config_path}` does not ask for suggestions",
      "ask the member whether their other chats may be read to judge them; if so, add `suggest yes` to its `ledger`",
    )
  }
  match ledger.claims(who).get(chat) {
    Some(Registered(by)) =>
      stop(
        Claimed,
        "`\{chat}` is registered, by `\{by}`",
        "read it with `\{@core.binary} pending --chat wechat:\{by}/\{chat}`",
      )
    Some(Aside(until) as claim) if claim.holds(now().day) =>
      stop(
        Claimed,
        "`\{chat}` is set aside\{until.map_or("", day => " until \{day}")}",
        "leave it, unless the member asks for it: `\{@core.binary} collect` registers it",
      )
    _ => ()
  }
  if @wechat.official(chat) {
    stop(
      Claimed,
      "`\{chat}` is an official account's",
      "leave it: only a chat with a person or a group is suggested",
    )
  }
  let answer = wxread(["messages", "--chat", chat, "--limit", "\{glimpses}"])
  let page = reading(() => @wechat.messages(answer))
  let latest = page.items
    .iter()
    .take(glimpses)
    .map(message => message.glimpse())
    .to_array()
  Glanced(chat~, FixedArray::from_array(latest.rev()))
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
