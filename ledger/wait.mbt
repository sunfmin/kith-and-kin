///|
/// What keeps a chat from being suggested: a member registered it, or it was set
/// aside, through a day or for good.
pub(all) enum Claim {
  Registered(@kith.Id)
  Aside(@kith.Date?)
}

///|
/// Whether it holds for what was said on `day`: a chat set aside is looked at
/// again for what is said after its day.
pub fn Claim::holds(self : Claim, day : @kith.Date) -> Bool {
  !(self is Aside(Some(until)) && until < day)
}

///|
/// The claims on WeChat's chats as `who` sees them, by the chat's id: their own,
/// and the groups others registered, which one member alone collects.
pub fn Ledger::claims(self : Ledger, who : @kith.Id) -> Map[String, Claim] {
  let claims : Map[String, Claim] = Map([])
  for entry in self.entries {
    match entry.record.head {
      Collect(chat~, ..) if chat.channel == "wechat" &&
        (chat.by == who || chat.group()) =>
        claims[chat.id] = Registered(chat.by)
      Aside(chat~, until~) if chat.channel == "wechat" &&
        chat.by == who &&
        !claims.contains(chat.id) => claims[chat.id] = Aside(until)
      _ => ()
    }
  }
  claims
}

///|
/// Whether `ledger.kith` asks for chats to be suggested.
pub fn Ledger::suggests(self : Ledger) -> Bool {
  !self.config("suggest").is_empty()
}

///|
/// What others said in a chat since its member last spoke there, and nobody
/// reviewed: the seconds of its first message and of its last.
pub struct Turn {
  first : Int64
  last : Int64
}

///|
/// The turn waiting in the chat `held`, none when its member spoke last or all
/// was reviewed; `mine` is whether a sender's id is the member's. A notice and a
/// message taken back wait for nothing.
pub fn Ledger::turn(
  self : Ledger,
  held : Collected,
  mine : (String) -> Bool,
) -> Turn? {
  let reviewed = self.reviewed(held.chat)
  let said = [
    for message in held.messages if message.sender != "" &&
    !message.recalled &&
    message.kind != "recall" => {
      (@kith.instant(message.at).unwrap().1, message.seq, message.sender)
    }
  ]
  said.sort()
  let mut turn : Turn? = None
  for one in said {
    let (at, seq, sender) = one
    if mine(sender) {
      turn = None
    } else if seq > reviewed {
      turn = Some({ first: turn.map_or(at, turn => turn.first), last: at, })
    }
  }
  turn
}

///|
/// How long a chat that never goes still is let go on, in seconds.
pub let longest : Int64 = 120L

///|
/// The second from which the turn is to be answered: its chat still for `still`
/// seconds, or going on for `longest`.
pub fn Turn::ready(self : Turn, still : Int64) -> Int64 {
  let quiet = self.last + still
  let most = self.first + longest
  if quiet < most {
    quiet
  } else {
    most
  }
}

///|
/// The open promises `who` made that came due by `now`, the soonest due first.
pub fn Ledger::reminders(
  self : Ledger,
  now : @kith.Now,
  who : @kith.Id,
) -> Array[@core.Promised] {
  [
    for one in self.open(now, promised => promised.from == "\{who}") if one.1
    is Some(due) &&
    due.came(now) => one.0
  ]
}
