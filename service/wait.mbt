///|
/// How often WeChat is asked what is new, at most, in seconds: 360 times an hour,
/// each a process of `wxread`'s. A chat is answered when it has been still for
/// 20, so one seen within 10 is answered no later than if it was seen at once.
let interval : Int64 = 10L

///|
/// How long `wxread` may take to list the chats, in seconds, before it is taken
/// to have stopped: as long as the run may, within these.
let patience : (Int32, Int32) = (5, 30)

///|
/// How long ago a chat that is not registered may have been active to be
/// suggested, in seconds: three days, a weekend and the evening before it.
let lately : Int64 = 259200L

///|
/// A run of `wait`: who waits, with what, and what it has seen so far.
priv struct Wait {
  git : Git
  who : @kith.Id
  zone : Int32
  /// Each chat of WeChat's list by its id.
  seen : Map[String, @wechat.Chat]
  /// The member's chats as the ledger holds them.
  held : Map[@kith.Chat, @ledger.Collected]
  /// For each of them, its last message when it was collected here.
  collected : Map[@kith.Chat, String]
}

///|
/// `wait`: blocks until there is something to act on, and answers it: a chat
/// whose turn is ready, a promise come due or a chat to judge, in that order;
/// nothing after `timeout` seconds. `next` names the promises and the chats to
/// judge that were told already.
async fn wait(
  dir : String?,
  still : Int32,
  timeout : Int32,
  next : String,
) -> @core.Answer {
  let end = @async.now() + timeout.to_int64() * 1000L
  let told = [ for one in next.split(",") if one != "" => one.to_owned() ]
  for one in told {
    if @kith.PromiseId::parse(one) is None && @kith.Chat::parse(one) is None {
      return @core.Answer::usage(
        "`--next` takes the `next` the last `wait` answered, not `\{next}`",
      )
    }
  }
  let git = Git::at(root(dir))
  let who = writer(git, @ledger.Ledger::read(files(git.root, _ => false)))
  let run : Wait = {
    git,
    who,
    zone: zone(),
    seen: Map([]),
    held: Map([]),
    collected: Map([]),
  }
  let still = still.to_int64()
  for first = true; ; first = false {
    // What another command wrote meanwhile counts.
    let ledger = @ledger.Ledger::read(files(git.root, _ => false))
    let listing = run.look(
      ledger,
      timeout.clamp(min=patience.0, max=patience.1),
    )
    let left = end - @async.now()
    let turns = if left <= 0L {
      None
    } else {
      @async.with_timeout_opt(left.to_int(), () => run.turns(ledger, listing))
    }
    let now = clock(run.zone)
    // Nothing is told twice, and what is settled need not be named.
    let due = ledger.reminders(now, who)
    let claims = ledger.claims(who)
    let told = told.filter(one => {
      match @kith.Chat::parse(one) {
        Some(chat) =>
          !(claims.get(chat.id) is Some(claim) && claim.holds(now.day))
        None => due.any(promised => promised.promise == one)
      }
    })
    let woke = (found, new : Array[String]) => {
      @core.Answer::Woke(found, next=[..told, ..new].join(","))
    }
    let ready = turns
      .unwrap_or([])
      .iter()
      .find_first(one => one.1.ready(still) <= now.second)
    if ready is Some((chat, _)) {
      let raw = @ledger.raw_path(chat)
      let ledger = @ledger.Ledger::read(files(git.root, dir => dir == raw))
      if ledger.pending(Some(chat), 100) is Pending([pending], left~) {
        return woke(Chat(pending, left~), [])
      }
    }
    if due.iter().find_first(one => !told.contains(one.promise))
      is Some(promised) {
      return woke(Reminder(promised), [promised.promise])
    }
    if ledger.suggests() &&
      run.candidate(claims, told, now) is Some((candidate, chat)) {
      return woke(Candidate(candidate), ["\{chat}"])
    }
    if first {
      listening()
    }
    // Until WeChat is asked again, or a turn is ready if that comes first.
    let every = if still / 2L < interval { still / 2L } else { interval }
    let soonest = turns
      .unwrap_or([])
      .iter()
      .map(one => one.1.ready(still) - now.second)
      .fold(init=every, (a, b) => if b < a { b } else { a })
    let pause = if soonest < 1L { 1000L } else { soonest * 1000L }
    let left = end - @async.now()
    if left <= pause {
      if left > 0L {
        @async.sleep(left.to_int())
      }
      return woke(Nothing, [])
    }
    @async.sleep(pause.to_int())
  }
}

///|
/// Stops when WeChat is not running here: `wxread` would go on answering what
/// WeChat last wrote.
async fn listening() -> Unit {
  if run("pgrep", ["-x", "WeChat|Weixin"]).code != 0 {
    stop(
      NoWechat,
      "WeChat is not running on this Mac, so no message would come",
      "ask the member to open WeChat here and log in, then run this again",
    )
  }
}

///|
/// Asks WeChat for its list of chats, the newest first: the first time as far as
/// the member's chats and those that may be suggested go, then as far as what is
/// new. Answers what `wxread` did, which names the account.
async fn Wait::look(
  self : Wait,
  ledger : @ledger.Ledger,
  patience : Int32,
) -> Json {
  let known = self.seen.values().map(chat => chat.last).maximum()
  for cursor = None {
    let answer = @async.with_timeout_opt(patience * 1000, () => {
      wxread(["chats", ..option("--cursor", cursor)])
    })
    guard answer is Some(answer) else {
      stop(
        WxreadFailed,
        "`wxread chats` did not answer in \{patience} seconds",
        "run `wxread doctor`, do what it says, then run this again",
      )
    }
    let page = reading(() => @wechat.chats(answer))
    for chat in page.items {
      self.seen[chat.id] = chat
    }
    let reached = match (page.items.last(), known) {
      (Some(chat), Some(known)) => chat.last.lexical_compare(known) < 0
      (Some(chat), None) =>
        self.chats(ledger).iter().all(one => self.seen.contains(one.chat.id)) &&
        (!ledger.suggests() || !recent(chat, clock(self.zone)))
      (None, _) => false
    }
    if page.next is None || reached {
      return answer
    }
    continue page.next
  }
}

///|
/// The WeChat chats the member registered.
fn Wait::chats(
  self : Wait,
  ledger : @ledger.Ledger,
) -> Array[@ledger.Registered] {
  ledger
  .registered()
  .filter(one => one.chat.by == self.who && one.chat.channel == "wechat")
}

///|
/// The turns waiting in the member's chats, the one waiting longest first, once
/// each chat with a message the ledger lacks is collected. `listing` names the
/// account.
async fn Wait::turns(
  self : Wait,
  ledger : @ledger.Ledger,
  listing : Json,
) -> Array[(@kith.Chat, @ledger.Turn)] {
  let turns = []
  for registered in self.chats(ledger) {
    let chat = registered.chat
    let load = async fn() {
      self.held[chat] = @ledger.Ledger::read(raw_files(self.git, chat)).held(
        chat,
      )
    }
    if !self.held.contains(chat) {
      load()
    }
    let newest = match self.collected.get(chat) {
      Some(last) => last
      None =>
        self.held[chat].messages
        .iter()
        .map(message => message.at)
        .maximum()
        .unwrap_or("")
    }
    if self.seen.get(chat.id) is Some({ last, .. }) &&
      last.lexical_compare(newest) > 0 {
      // WeChat's times are whole seconds: collected within the last one, a
      // message later in it would not show as new.
      if @kith.instant(last) is Some((_, at)) && clock(self.zone).second <= at {
        @async.sleep(1000)
      }
      self.git.alone("fetch", () => {
        let fetch : Fetch = {
          git: self.git,
          store: Store::of(ledger),
          again: Some(1),
          latest: true,
          dry_run: false,
          failed: [],
        }
        if fetch.chat(registered) is (_, Some(fault)) {
          raise Stop(@core.Answer::faults([fault]))
        }
      })
      load()
      self.collected[chat] = last
    }
    if ledger.turn(self.held[chat], sender => {
        @wechat.mine(listing, chat, sender)
      })
      is Some(turn) {
      turns.push((chat, turn))
    }
  }
  turns.sort_by_key(one => one.1.first)
  turns
}

///|
/// Whether the chat was active lately.
fn recent(chat : @wechat.Chat, now : @kith.Now) -> Bool {
  @kith.instant(chat.last) is Some((_, at)) && at >= now.second - lately
}

///|
/// The chat active last that is nobody's yet and was not told, as it is answered
/// and as `next` names it.
fn Wait::candidate(
  self : Wait,
  claims : Map[String, @ledger.Claim],
  told : Array[String],
  now : @kith.Now,
) -> (@core.Candidate, @kith.Chat)? {
  let chats = self.seen.values().filter(chat => recent(chat, now)).collect()
  chats.sort_by((a, b) => b.last.lexical_compare(a.last))
  for chat in chats {
    if !claimed(claims.get(chat.id), chat, self.zone) &&
      @kith.Chat::new("wechat", "\{self.who}", chat.id) is Some(named) &&
      !told.contains("\{named}") {
      return Some(({ chat: chat.id, name: chat.name, }, named))
    }
  }
  None
}
