// The one place that builds curl's command lines: an S3-compatible store,
// reached by curl's own signing. The credentials come from the environment
// and go to curl on its stdin, never in its arguments.

///|
/// The variable that holds the name of the store's key.
pub let store_key : String = "KITH_STORE_ACCESS_KEY_ID"

///|
/// The variable that holds the store's secret.
pub let store_secret : String = "KITH_STORE_SECRET_ACCESS_KEY"

///|
/// The store, with what opens it.
priv struct Store {
  at : @ledger.Store
  /// curl's configuration that holds the credentials.
  login : String
}

///|
/// The store the ledger configures, none without one; stops when the
/// environment lacks its credentials.
fn Store::of(ledger : @ledger.Ledger) -> Store? raise Stop {
  guard ledger.store() is Some(at) else { None }
  let held = name => @env.get_env_var(name).unwrap_or("")
  let key = held(store_key)
  let secret = held(store_secret)
  if key == "" || secret == "" {
    stop(
      NoStore,
      "the environment lacks the credentials of the store `\{at.address}`",
      "set `\{store_key}` and `\{store_secret}` in the environment this runs in",
    )
  }
  let login = "\{key}:\{secret}"
    .replace_all(old="\\", new="\\\\")
    .replace_all(old="\"", new="\\\"")
  Some({ at, login: "user = \"\{login}\"\n", })
}

///|
/// Asks the store about `path`, and answers the HTTP status and what came on
/// stdout before it; stops when there is no HTTP answer.
async fn Store::ask(
  self : Store,
  path : String,
  args : Array[String],
) -> (Int32, String) {
  let url = "\{self.at.address}/\{path}"
  // `-q` first: no `.curlrc` of this machine's changes what is sent. No limit
  // on the whole, which a large file would pass: only on silence.
  let ran = run(
    "curl",
    [
      "-q",
      "--silent",
      "--show-error",
      "--config",
      "-",
      "--aws-sigv4",
      "aws:amz:\{self.at.region}:s3",
      "--connect-timeout",
      "20",
      "--speed-limit",
      "1",
      "--speed-time",
      "60",
      "--write-out",
      "\n%{http_code}",
      ..args,
      url,
    ],
    input=self.login,
  )
  guard ran.code == 0 && ran.out.rev_split_once("\n") is Some((body, status)) else {
    stop(
      StoreFailed,
      "the store `\{self.at.address}` did not answer: \{ran.err.trim()}",
      "check the `store` of `\{@ledger.config_path}` and this machine's network, then run this again",
    )
  }
  (@string.parse_int(status) catch { _ => 0 }, body.to_owned())
}

///|
/// Stops with the store's refusal of `path`.
fn[T] Store::refused(
  self : Store,
  path : String,
  status : Int32,
  body : String,
) -> T raise Stop {
  stop(
    StoreFailed,
    "the store refused `\{self.at.address}/\{path}`: HTTP \{status} \{error_code(body)}",
    "check `\{store_key}`, `\{store_secret}` and the `store` of `\{@ledger.config_path}`, then run this again",
  )
}

///|
/// The code of a refusal as S3 writes one; empty for none.
fn error_code(body : String) -> String {
  guard body.split_once("<Code>") is Some((_, rest)) &&
    rest.split_once("</Code>") is Some((code, _)) else {
    ""
  }
  code.to_owned()
}

///|
/// Puts the bytes of `from` at their path, unless they are there.
async fn Store::put(self : Store, from : String, sha256 : String) -> Unit {
  let path = @ledger.media_path(sha256)
  let size = @fs.file_size(from)
  let (status, length) = self.ask(path, [
    "--head", "--output", "/dev/null", "--write-out", "%header{content-length}\n%{http_code}",
  ])
  guard !(status == 200 && length == "\{size}") else { () }
  let (status, body) = self.ask(path, [
    "--upload-file",
    from,
    "--header",
    "x-amz-content-sha256: \{sha256}",
  ])
  if status != 200 {
    self.refused(path, status, body)
  }
}

///|
/// Writes the bytes the store has of `sha256` to `to`; stops when it has none,
/// or others.
async fn Store::get(self : Store, sha256 : String, to : String) -> Unit {
  let path = @ledger.media_path(sha256)
  let (status, _) = self.ask(path, ["--output", to])
  if status != 200 {
    let body = @fs.read_text(to) catch { _ => "" }
    @fs.remove(to, allow_missing=true)
    self.refused(path, status, body)
  }
  if sha256_of(to) != sha256 {
    @fs.remove(to)
    stop(
      StoreFailed,
      "the store has other bytes at `\{self.at.address}/\{path}`",
      "delete that object from the store, then put the file back there from a copy whose SHA-256 is its name",
    )
  }
}

///|
/// Stops unless the store answers these credentials. It asks for a file there
/// is not: a store that lets nobody list it says it refuses that, signed or
/// not found.
async fn Store::answers(self : Store) -> Unit {
  let path = @ledger.media_path("0".repeat(64))
  let (status, body) = self.ask(path, [])
  if status != 200 && !(error_code(body) is ("NoSuchKey" | "AccessDenied")) {
    self.refused(path, status, body)
  }
}

///|
/// The SHA-256 of the file at `path`.
async fn sha256_of(path : String) -> String {
  let ran = run("shasum", ["-a", "256", "--", path])
  guard ran.code == 0 && ran.out.length() > 64 else {
    stop(
      GitFailed,
      "`\{path}` cannot be read: \{ran.err.trim()}",
      "check the file is there and readable, then run this again",
    )
  }
  // It writes a backslash first when it escapes the path.
  ran.out.trim_start(chars="\\")[:64].to_owned()
}
