///|
/// A run of `fetch`: what it fetches with, and each file it could not.
priv struct Fetch {
  git : Git
  store : Store?
  again : Int32?
  /// For a run someone waits on: the seconds a page of messages may take. Such a
  /// run reads only what is new, and no file an earlier day still lacks.
  within : Int32?
  dry_run : Bool
  failed : Array[@core.Failed]
}

///|
/// `fetch`: adds to each chat the member running it registered what WeChat has
/// of it that is new, reading again from `again` days before what is held, or
/// the whole chat for none. A chat or a file that fails loses nothing of the
/// others.
async fn fetch(dir : String?, again : Int32?, dry_run : Bool) -> @core.Answer {
  let git = Git::at(root(dir))
  // Other commands wait for each write alone: a first run may take hours.
  git.alone("fetch", () => {
    let texts = files(git.root, _ => false)
    let ledger = @ledger.Ledger::read(texts)
    let who = writer(git, ledger)
    let run : Fetch = {
      git,
      store: Store::of(ledger),
      again,
      within: None,
      dry_run,
      failed: [],
    }
    let chats : Array[@core.Grown] = []
    let faults : Array[@core.Fault] = []
    for registered in ledger.registered() {
      guard registered.chat.by == who && registered.chat.channel == "wechat" else {
        continue
      }
      let (lines, raw, fault) = run.chat(registered)
      texts.append(raw)
      chats.push({ chat: "\{registered.chat}", lines, })
      if fault is Some(fault) {
        faults.push(fault)
        run.failed.push({ what: "\{registered.chat}", error: fault.message, })
      }
    }
    if !faults.is_empty() &&
      faults.length() == chats.length() &&
      chats.all(chat => chat.lines == 0) {
      raise Stop(@core.Answer::faults(faults))
    }
    Fetched(
      chats=FixedArray::from_array(chats),
      failed=FixedArray::from_array(run.failed),
      // Read from the raw files as this run left them: no more of WeChat.
      wiki=@ledger.Ledger::read(texts).wiki(_ => true),
    )
  })
}

///|
/// Adds what is new of one chat, a page at a time, and answers how many lines
/// it grew by, its raw files as they are then, and why `wxread` stopped it, if
/// it did.
async fn Fetch::chat(
  self : Fetch,
  registered : @ledger.Registered,
) -> (Int32, Array[@ledger.Text], @core.Fault?) {
  let chat = registered.chat
  let agreed : @ledger.Span = {
    from: midnight(registered.from),
    to: match registered.until {
      Some(day) => Some(midnight(day.plus(1)))
      None => None
    },
  }
  let mut raw = raw_files(self.git, chat)
  let mut lines = 0
  try {
    let spans = @ledger.Ledger::read(raw).held(chat).spans(agreed, self.again)
    for i, span in spans {
      guard self.within is None || i == spans.length() - 1 else { continue }
      let mut cursor = None
      while true {
        let page = wechat_messages(chat.id, span, cursor, self.within)
        let news = self.news(chat, page.items, raw)
        let added = add(self.git, chat, news, self.dry_run, raw)
        lines += added.lines
        raw = added.raw
        cursor = page.next
        if cursor is None {
          break
        }
      }
    }
  } catch {
    Stop(Refused(faults~, ..)) if faults[0].code is WxreadFailed =>
      return (lines, raw, Some(faults[0]))
    error => raise error
  }
  (lines, raw, None)
}

///|
/// The raw lines a page of messages adds to the chat of the raw files `raw`,
/// the bytes of each file they name stored already.
async fn Fetch::news(
  self : Fetch,
  chat : @kith.Chat,
  messages : Array[@wechat.Message],
  raw : Array[@ledger.Text],
) -> Array[Map[String, Json]] {
  let held = @ledger.Ledger::read(raw).held(chat).by_id()
  let news = []
  for message in messages {
    news.append(message.lines(held))
    for file in message.files {
      let wanted = match held.get(message.id) {
        Some(held) => held.lacks(file=file.id)
        None => true
      }
      guard wanted && file.present else { continue }
      let kept = self.keep(chat, file) catch {
        Stop(Refused(error~, faults~)) if faults[0].code is WxreadFailed => {
          self.failed.push({ what: "\{chat}/\{message.id}", error, })
          None
        }
        error => raise error
      }
      if kept is Some(kept) {
        news.push(
          @ledger.raw_line("file", message.id, {
            "file": file.id,
            "sha256": kept.sha256,
            "size": kept.size,
            "content_type": kept.content_type,
            "name": kept.name,
          }),
        )
      }
    }
  }
  news
}

///|
/// Takes a file out of WeChat and stores its bytes: in the store, or without
/// one, or when git has them, at their path in the ledger. None when WeChat
/// does not hold it.
async fn Fetch::keep(
  self : Fetch,
  chat : @kith.Chat,
  file : @wechat.File,
) -> @core.Kept? {
  let part = "\{self.git.dir}/\{@core.binary}.fetch.part"
  @fs.remove(part, allow_missing=true)
  guard wechat_file(chat.id, file, part) is Some(content_type) else {
    @fs.remove(part, allow_missing=true)
    return None
  }
  let sha256 = sha256_of(part)
  let size = @fs.file_size(part).to_double()
  let path = "\{self.git.root}/\{@ledger.media_path(sha256)}"
  if !self.dry_run && !@fs.exists(path) {
    match self.store {
      Some(store) => store.put(part, sha256)
      None => {
        @fs.mkdir(
          path.rev_split_once("/").unwrap().0,
          recursive=true,
          allow_existing=true,
        )
        @fs.rename(part, path, replace=true)
      }
    }
  }
  @fs.remove(part, allow_missing=true)
  Some({ sha256, size, content_type, name: file.name, })
}

///|
/// The raw files of `chat`.
async fn raw_files(git : Git, chat : @kith.Chat) -> Array[@ledger.Text] {
  let dir = @ledger.raw_path(chat)
  files(git.root, path => path == dir).filter(text => {
    text.0.has_prefix("\{dir}/")
  })
}

///|
/// Adds `news` to the chat's raw files as they are now, while no other command
/// writes; with `dry_run`, only to `raw`.
async fn add(
  git : Git,
  chat : @kith.Chat,
  news : Array[Map[String, Json]],
  dry_run : Bool,
  raw : Array[@ledger.Text],
) -> @ledger.Added {
  git.alone("write", () => {
    let raw = if dry_run { raw } else { raw_files(git, chat) }
    match @ledger.add(raw, chat, news) {
      Err(faults) => raise Stop(@core.Answer::faults(faults))
      Ok(added) => {
        if !dry_run {
          for text in added.files {
            save("\{git.root}/\{text.0}", text.1)
          }
        }
        added
      }
    }
  })
}

///|
/// What `date` prints for `args`.
async fn date(args : Array[String]) -> String {
  let ran = run("date", args)
  guard ran.code == 0 else {
    stop(GitFailed, "`date` failed: \{ran.err}", "check `date` is macOS's own")
  }
  ran.out.trim().to_owned()
}

///|
/// When `day` begins where this machine is, as a raw line writes a time.
async fn midnight(day : @kith.Date) -> String {
  let seconds = date(["-j", "-f", "%Y-%m-%d %H:%M:%S", "\{day} 00:00:00", "+%s"])
  date(["-u", "-r", seconds, "+%Y-%m-%dT%H:%M:%SZ"])
}

///|
/// The message `source` names, and its chat's raw files; stops when there is
/// none.
async fn sourced(
  git : Git,
  source : String,
) -> (@kith.Source, @ledger.Message, Array[@ledger.Text]) {
  if @kith.Source::parse(source) is Some(source) {
    let raw = raw_files(git, source.chat)
    if @ledger.Ledger::read(raw).held(source.chat).by_id().get(source.message)
      is Some(message) {
      return (source, message, raw)
    }
  }
  stop(
    Unknown,
    "no message of the raw files is `\{source}`",
    "name the message by the `source` that `\{@core.binary} pending` or `search` answers",
  )
}

///|
/// `transcript`: adds what was said in a message to its raw file.
async fn transcript(
  dir : String?,
  source : String,
  said : @ledger.Transcript,
  dry_run : Bool,
) -> @core.Answer {
  let git = Git::at(root(dir))
  let who = writer(git, @ledger.Ledger::read(files(git.root, _ => false)))
  let (source, message, raw) = sourced(git, source)
  let by = source.chat.by
  if by != who {
    stop(
      NotYours,
      "`\{by}` collects `\{source.chat}`, and a raw file has one writer",
      "`\{by}` runs this in their own clone",
    )
  }
  let line = @ledger.raw_line("transcript", message.id, {
    "text": said.text,
    "by": said.by,
  })
  let added = add(git, source.chat, [line], dry_run, raw)
  Transcribed({ value: added.files.get(0).map(text => text.0), })
}

///|
/// `file`: writes a file that a message carries at `out`, from the ledger or
/// its store.
async fn file(
  dir : String?,
  source : String,
  wanted : String?,
  out : String,
  raw : Bool,
) -> @core.Answer {
  let git = Git::at(root(dir))
  let (_, message, _) = sourced(git, source)
  let carried = [
    for one in message.files if wanted is None || wanted == Some(one.file) =>
      one
  ]
  let kept = match carried {
    [] =>
      stop(
        NoFile,
        "`\{source}` carries no such file",
        "`\{@core.binary} pending` and `search` answer each message's `files`",
      )
    [{ kept: { value: Some(kept), }, .. }] => kept
    [_] =>
      stop(
        NoFile,
        "WeChat did not hold this file of `\{source}` when its chat was fetched",
        "`\{@core.binary} missing` says what brings it",
      )
    _ => {
      let ids = carried.map(one => one.file).join("`, `")
      return @core.Answer::usage(
        "`\{source}` carries several files: give one of `\{ids}` as `--file`",
      )
    }
  }
  let here = "\{git.root}/\{@ledger.media_path(kept.sha256)}"
  let part = "\{out}.part"
  if @fs.exists(here) {
    let ran = run("cp", ["--", here, part])
    if ran.code != 0 {
      stop(
        GitFailed,
        "`\{out}` cannot be written: \{ran.err.trim()}",
        "give an `--out` in a directory that is there and writable",
      )
    }
  } else {
    let ledger = @ledger.Ledger::read(files(git.root, _ => false))
    guard Store::of(ledger) is Some(store) else {
      stop(
        NoFile,
        "this clone does not have the file: it is too large for git, on the machine of the member who collects the chat",
        "they add a `store` to `\{@ledger.config_path}`, then run `\{@core.binary} offload` and `sync`",
      )
    }
    store.get(kept.sha256, part)
  }
  let content_type = if kept.content_type == @wechat.WXGF && !raw {
    decode_wxgf(part, source)
  } else {
    kept.content_type
  }
  @fs.rename(part, out, replace=true)
  File(path=@fs.realpath(out), kept, content_type~)
}

///|
/// Replaces the `wxgf` image at `path` by a PNG of its first frame, decoded by
/// `ffmpeg`, and answers the PNG's content type.
async fn decode_wxgf(path : String, source : String) -> String {
  let hevc = "\{path}.hevc"
  // No stream is no image: ffmpeg says so.
  @fs.write_binary(hevc, @wechat.hevc_of(@fs.read_binary(path)).unwrap_or([]))
  let ran = run("ffmpeg", [
    "-nostdin", "-v", "error", "-y", "-f", "hevc", "-i", hevc, "-frames:v", "1",
    "-update", "1", "-f", "image2", "-c:v", "png", path,
  ]) catch {
    error if @async.is_being_cancelled() => raise error
    error => { code: -1, out: "", err: "ffmpeg does not run: \{error}", }
  }
  @fs.remove(hevc)
  if ran.code != 0 {
    @fs.remove(path, allow_missing=true)
    stop(
      NoFile,
      "the `\{@wechat.WXGF}` image of `\{source}` cannot be decoded: \{ran.err.trim()}",
      "install ffmpeg (`brew install ffmpeg`), or write it as it is kept with `--raw`",
    )
  }
  "image/png"
}

///|
/// The files of `media` in this clone.
async fn media(git : Git) -> Array[String] {
  let found = []
  let top = "\{git.root}/media"
  guard @fs.exists(top) else { found }
  for two in @fs.readdir(top, include_hidden=false, sort=true) {
    guard @fs.kind("\{top}/\{two}") is Directory else { continue }
    for name in @fs.readdir("\{top}/\{two}", include_hidden=false, sort=true) {
      let path = "media/\{two}/\{name}"
      if @ledger.Place::of(path) is Some(Media) {
        found.push(path)
      }
    }
  }
  found
}

///|
/// `offload`: moves each file of `media` in this clone to the store: puts it
/// there, reads it back, and only then removes it here.
async fn offload(dir : String?, dry_run : Bool) -> @core.Answer {
  let git = Git::at(root(dir))
  let ledger = @ledger.Ledger::read(files(git.root, _ => false))
  guard Store::of(ledger) is Some(store) else {
    stop(
      NoStore,
      "`\{@ledger.config_path}` has no `store`",
      "add one as `\{@core.binary} help \{@core.format_topic}` says",
    )
  }
  git.alone("offload", () => {
    let moved = media(git)
    if !dry_run {
      for path in moved {
        let here = "\{git.root}/\{path}"
        let sha256 = path.rev_split_once("/").unwrap().1.to_owned()
        if sha256_of(here) != sha256 {
          stop(
            NoFile,
            "`\{path}` holds other bytes than its name says",
            "put it back, `git restore \{path}`, or delete it, then run this again",
          )
        }
        store.put(here, sha256)
        let back = "\{git.dir}/\{@core.binary}.offload.part"
        store.get(sha256, back)
        @fs.remove(back)
        git.alone("write", () => @fs.remove(here))
      }
    }
    Offloaded(FixedArray::from_array(moved))
  })
}
