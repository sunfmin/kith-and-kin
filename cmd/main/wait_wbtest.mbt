///|
/// `sender` writes `text` in `chat`, `ago` seconds before now.
async fn World::say(
  self : World,
  chat : String,
  sender : String,
  text : String,
  ago~ : Int32 = 0,
) -> Unit {
  self.change(
    (
      $|(now - \{ago} | floor | todate) as $at
      $|| .messages["\{chat}"] |= . + [{id: ("w" + (length | tostring)), at: $at, sender: {id: "\{sender}", display_name: "\{sender}"},
      $|    kind: "text", text: {text: "\{text}"}, type: 1, subtype: 0, content: "\{text}"}]
      $|| .chats |= (map(if .id == "\{chat}" then .last_message_at = ([.last_message_at, $at] | max) else . end)
      $|    | sort_by(.last_message_at) | reverse)
    ),
  )
}

///|
/// Records that all the ledger holds of felix's two chats was read.
async fn World::review(self : World) -> Unit {
  let page = self.felix.ok(["pending"])
  guard page is { "pending": Array(chats), .. } else { fail("no page") }
  for chat in chats {
    guard chat is { "chat": String(id), "seq": Number(seq, ..), .. } else {
      fail(chat.stringify())
    }
    self.felix.ok(["reviewed", id, "\{seq.to_int()}"]) |> ignore
  }
}

///|
/// A world where everything was fetched and reviewed.
async fn waiting(body : async (World) -> Unit) -> Unit {
  wechat(world => {
    world.felix.ok(["fetch"]) |> ignore
    world.review()
    world.calls() |> ignore
    body(world)
  })
}

///|
/// What a `wait` answered: what woke it, the words or the id of it, and its
/// `next`.
fn woke(answer : Json) -> (String, Array[String], String) raise {
  guard answer is { "woke": String(what), "next": String(next), .. } else {
    fail(answer.stringify())
  }
  let of_ = match answer {
    { "pending": [{ "messages": Array(messages), .. }], .. } =>
      messages.map(message => {
        if message is { "text": String(text), .. } {
          text
        } else {
          ""
        }
      })
    { "promises": [{ "promise": String(id), .. }], .. } => [id]
    { "candidates": [{ "chat": String(id), .. }], .. } => [id]
    _ => []
  }
  (what, of_, next)
}

///|
/// What is open now: a run that waits for nothing to come.
async fn World::open(
  self : World,
  next~ : String = "",
) -> (String, Array[String], String) {
  woke(self.felix.ok(["wait", "--timeout", "1", "--next", next]))
}

///|
let nothing : (String, Array[String], String) = ("nothing", [], "")

///|
async test "wait answers a chat once it is still, with all that was said" {
  waiting(world => {
    // With nothing to answer, it waits its whole timeout.
    let began = @async.now()
    assert_eq(world.open(), nothing)
    assert_true(@async.now() - began >= 1000L)
    world.say("wxid_lina", "wxid_lina", "one", ago=5)
    // The last two in one second, the third once the second was seen.
    @async.sleep(1000 - (@async.now() % 1000L).to_int())
    world.say("wxid_lina", "wxid_lina", "two")
    @async.with_task_group(group => {
      group.spawn_bg(() => {
        @async.sleep(500)
        world.say("wxid_lina", "wxid_lina", "three")
      })
      let answer = world.felix.ok(["wait", "--still", "4", "--timeout", "60"])
      assert_eq(woke(answer), ("chat", ["one", "two", "three"], ""))
      // As `pending` answers it.
      let page = world.felix.ok(["pending"])
      guard (answer, page)
        is ({ "pending": a, "left": b, .. }, { "pending": c, "left": d, .. }) else {
        fail(page.stringify())
      }
      assert_eq((a, b), (c, d))
    })
    // Only registered chats were read, and each poll opened no message database.
    let calls = world.calls()
    assert_true(calls.filter(call => call.has_prefix("chats")).length() > 1)
    for call in calls {
      assert_true(
        call.has_prefix("chats --no-recent") ||
        call.has_prefix("messages --chat wxid_lina ") ||
        call.has_prefix("messages --chat 900@chatroom "),
        msg=call,
      )
    }
    // Reviewed, or answered by the member, it waits no more.
    world.review()
    assert_eq(world.open(), nothing)
    world.say("wxid_lina", "wxid_lina", "and?", ago=40)
    world.say("wxid_lina", "wxid_felix", "here", ago=30)
    world.say("900@chatroom", "wxid_lina", "who?", ago=40)
    world.say("900@chatroom", "wxid_felix", "me", ago=30)
    assert_eq(world.open(), nothing)
  })
}

///|
async test "of two chats wait answers the one that waited longest, then reminders" {
  waiting(world => {
    let { felix, .. } = world
    world.say("wxid_lina", "wxid_lina", "later", ago=50)
    world.say("900@chatroom", "wxid_bo", "first", ago=125)
    // One that never goes still has waited long enough.
    world.say("900@chatroom", "wxid_bo", "still going", ago=10)
    world.say("900@chatroom", "wxid_bo", "now", ago=3)
    let promise = async fn(due) {
      let made = felix.ok([
        "promise", "felix", "li-na", "--date", "2026-12-05", "--due", due, "--text",
        "call",
      ])
      guard made is { "record": String(record), .. } else { fail("no record") }
      record.split(" ").to_array()[2].to_owned()
    }
    let day = promise("2026-12-06")
    let time = promise("2026-12-06T09:00+08:00")
    promise("9999-12-31T09:00+08:00") |> ignore
    assert_eq(world.open(), ("chat", ["first", "still going", "now"], ""))
    felix.ok(["reviewed", "wechat:felix/900@chatroom", "4"]) |> ignore
    assert_eq(world.open(), ("chat", ["later"], ""))
    world.review()
    // Each once in a run of waits, and again without `next`.
    assert_eq(world.open(), ("reminder", [time], time))
    assert_eq(world.open(next=time), ("reminder", [day], "\{time},\{day}"))
    assert_eq(
      world.open(next="\{time},\{day}"),
      ("nothing", [], "\{time},\{day}"),
    )
    assert_eq(world.open(), ("reminder", [time], time))
    // What is settled is named no more.
    felix.ok(["done", time]) |> ignore
    assert_eq(world.open(next="\{time},\{day}"), ("nothing", [], day))
    assert_eq(felix.refused(["wait", "--next", "all"]).code, Usage)
  })
}

///|
/// The processes whose command line names the world's directory.
async fn World::processes(self : World) -> String {
  let (_, out) = self.felix.spawn("/usr/bin/pgrep", ["-fl", "\{self.top}/bin/"])
  out
}

///|
/// From now on `wxread` never answers `command`, and the rest as before.
async fn World::hang(self : World, command : String) -> Unit {
  let wxread = "\{self.top}/bin/wxread"
  let answers = "\{self.top}/bin/answers"
  if !@fs.exists(answers) {
    @fs.rename(wxread, answers)
  }
  @fs.write_text(
    wxread,
    (
      $|#!/bin/sh
      $|[ "$1" = \{command} ] || exec \{answers} "$@"
      $|exec /usr/bin/perl -e 'sleep 60' \{wxread}
      $|
    ),
    create_mode=CreateOrTruncate,
  )
  @fs.chmod(wxread, 0o755)
}

///|
async test "wait refuses with the fix once wxread or WeChat stops, and leaves no process" {
  waiting(world => {
    let { felix, .. } = world
    // Midway: a second account logs in, and wxread asks for one.
    @async.with_task_group(group => {
      group.spawn_bg(() => {
        @async.sleep(1000)
        world.change(".accounts += [\"wxid_other_9\"]")
      })
      let fault = felix.refused(["wait", "--still", "2", "--timeout", "60"])
      assert_eq(fault.code, WxreadFailed)
      assert_true(fault.message.contains("pass --account"), msg=fault.message)
    })
    assert_true(world.calls().length() > 1)
    world.change(".accounts = .accounts[:1]")
    // Midway too: the member quits WeChat.
    let pgrep = "\{world.top}/bin/pgrep"
    @async.with_task_group(group => {
      group.spawn_bg(() => {
        @async.sleep(1500)
        @fs.remove(pgrep)
        @fs.symlink(target="/usr/bin/false", pgrep)
      })
      let fault = felix.refused(["wait", "--still", "2", "--timeout", "8"])
      assert_eq(fault.code, NoWechat)
      assert_true(fault.fix.contains("open WeChat"))
    })
    assert_true(world.calls().length() > 1)
    // What is there already is answered all the same.
    world.say("wxid_lina", "wxid_lina", "hello", ago=30)
    assert_eq(world.open(), ("chat", ["hello"], ""))
    world.review()
    @fs.remove(pgrep)
    @fs.symlink(target="/usr/bin/true", pgrep)
    assert_eq(world.processes(), "")
    async fn killed(signal : String) {
      @async.with_task_group(group => {
        let wait = @process.spawn(
          group,
          felix.exe,
          ["wait", "--still", "2", "--timeout", "60"],
          cwd=felix.dir,
          extra_env=felix.env,
          stdin=Empty,
          stdout=Discard,
          stderr=Discard,
          accepted_exit_code=_ => true,
        )
        @async.sleep(1500)
        felix.spawn("kill", [signal, "\{wait.pid}"]) |> ignore
        assert_true(wait.wait() != 0)
      })
      // A `wxread` that was listing the chats ends with its answer.
      @async.with_timeout(5000, () => {
        while world.processes() != "" {
          @async.sleep(50)
        }
      })
    }

    killed("-9")
    killed("-TERM")
    world.say("wxid_lina", "wxid_lina", "there?", ago=30)
    for command in ["messages", "chats"] {
      world.hang(command)
      killed("-TERM")
      let fault = felix.refused(["wait", "--timeout", "1"])
      assert_eq(fault.code, WxreadFailed)
      assert_true(
        fault.message.contains("`wxread \{command}` did not answer"),
        msg=fault.message,
      )
      assert_eq(world.processes(), "")
    }
  })
}

///|
async test "a chat nobody registered is read only where the ledger asks, and kept nowhere" {
  waiting(world => {
    @fs.mkdir("\{world.top}/tmp")
    let world = world.with_env({ "TMPDIR": "\{world.top}/tmp" })
    let { felix, .. } = world
    let words = "may I ask the price"
    world.change(".page = 100")
    world.change(
      (
        #|.chats += [{id: "gh_news", display_name: "News", kind: "direct", last_message_at: null}]
        #|| .messages.gh_news = []
      ),
    )
    world.say("gh_news", "gh_news", "read all about it", ago=5)
    for n in 0..<12 {
      world.say("wxid_secret", "wxid_secret", "\{words} \{n}", ago=60 - n)
    }
    let read = async fn() {
      world
      .calls()
      .filter(call => {
        !call.has_prefix("chats") &&
        !call.contains("--chat wxid_lina ") &&
        !call.contains("--chat 900@chatroom ")
      })
    }
    // Off: not by any command that reads WeChat.
    assert_eq(world.open(), nothing)
    felix.ok(["candidates"]) |> ignore
    felix.ok(["fetch"]) |> ignore
    assert_eq(felix.refused(["glance", "wxid_secret"]).code, NoSuggest)
    assert_eq(read(), [])
    felix.put("ledger.kith", felix.read("ledger.kith") + "  suggest  yes\n")
    felix.ok(["fmt"]) |> ignore
    let secret = "wechat:felix/wxid_secret"
    assert_eq(world.open(), ("candidate", ["wxid_secret"], secret))
    assert_eq(world.open(next=secret), ("nothing", [], secret))
    assert_eq(read(), [])
    let seen = felix.ok(["glance", "wxid_secret"])
    guard seen
      is {
        "glance": [
          { "text": String(first), .. },
          ..,
          { "text": String(last), .. },
        ] as glance,
        ..
      } else {
      fail(seen.stringify())
    }
    assert_eq((first, last), ("\{words} 2", "\{words} 11"))
    assert_true(glance is Array(messages) && messages.length() == 10)
    assert_eq(read(), ["messages --chat wxid_secret --limit 10"])
    let (code, found) = felix.spawn("grep", [
      "-rl",
      words,
      felix.dir,
      "\{world.top}/tmp",
    ])
    assert_eq((code, found), (1, ""))
    for id in ["gh_news", "wxid_lina"] {
      assert_eq(felix.refused(["glance", id]).code, Claimed)
    }
    // Set aside by the agent through a day, it comes back with what is new.
    let aside = ["aside", "wechat", "wxid_secret"]
    felix.ok([..aside, "--until", "9999-12-30"]) |> ignore
    assert_eq(world.open(next=secret), nothing)
    assert_eq(felix.refused(["glance", "wxid_secret"]).code, Claimed)
    felix.ok([..aside, "--until", "2026-12-05"]) |> ignore
    assert_eq(world.open(), ("candidate", ["wxid_secret"], secret))
    // For good, by the member.
    felix.ok(aside) |> ignore
    world.calls() |> ignore
    world.say("wxid_secret", "wxid_secret", "hello?")
    assert_eq(world.open(), nothing)
    assert_true(
      felix.ok(["candidates"])
      is { "candidates": [{ "chat": "77@chatroom", .. }], .. },
    )
    assert_eq(read(), [])
    // Registered, it is the ledger's, and no longer set aside.
    felix.ok(["collect", "wechat", "wxid_secret", "--from", "2026-12-01"])
    |> ignore
    assert_false(felix.read("members/felix.kith").contains("aside"))
    world.say("wxid_secret", "wxid_secret", "hello again", ago=130)
    assert_true(world.open() is ("chat", _, _))
    felix.ok(["check"]) |> ignore
  })
}

///|
async test "ledgers of two trades, in their own words, pass every command" {
  for trade in ["painting-school", "boatyard"] {
    let config = @fs.read_text("tests/ledgers/\{trade}.kith")
    wechat(world => {
      let { felix, .. } = world
      felix.put("ledger.kith", config)
      let ran : Map[String, Unit] = Map([])
      let ok = async fn(args : Array[String]) {
        ran[args[0]] = ()
        felix.ok(args)
      }
      let source = ["--source", "\{lina}/81"]
      let ids = { "person": "li-na", "company": "acme", "deal": "acme-1" }
      ok(["doctor"]) |> ignore
      ok(["init"]) |> ignore
      ok(["member", "felix", "--name", "Felix"]) |> ignore
      ok(["company", "acme", "--name", "Acme"]) |> ignore
      ok(["person", "li-na", "--company", "acme"]) |> ignore
      ok([
        "deal", "acme-1", "--name", "One", "--person", "li-na", "--company", "acme",
      ])
      |> ignore
      ok(["collect", "wechat", "wxid_lina", "--from", "2026-12-01"]) |> ignore
      ok(["fetch"]) |> ignore
      ok(["candidates"]) |> ignore
      ok(["glance", "wxid_secret"]) |> ignore
      ok(["aside", "wechat", "wxid_secret"]) |> ignore
      ok(["missing"]) |> ignore
      ok(["untranscribed"]) |> ignore
      ok(["file", "\{lina}/82", "--out", "\{world.top}/out"]) |> ignore
      ok(["transcript", "\{lina}/82", "--text", "hm", "--by", "x"]) |> ignore
      assert_true(ok(["wait"]) is { "woke": "chat", .. })
      ok(["talk", "li-na", "--text", "x", "--quote", "下周见", ..source])
      |> ignore
      ok(["fact", "acme", "--text", "x"]) |> ignore
      for settle in ["done", "drop"] {
        guard ok(["promise", "felix", "li-na", "--text", settle])
          is { "record": String(record), .. } else {
          fail("no record")
        }
        ok([settle, record.split(" ").to_array()[2].to_owned()]) |> ignore
      }
      // Every stage and every field the ledger declares, by its own words.
      let blocks = @kith.File::parse(config).blocks
      let records = [
        for block in blocks if block.record is Some(record) => record
      ]
      let stages = records[0].values("stage")
      for stage in stages {
        ok(["stage", "acme-1", stage]) |> ignore
      }
      let known = async fn(kind) {
        guard ok(["show", ids[kind]])
          is { "known": Array(known), "missing": Array(missing), .. } else {
          fail("nothing shown")
        }
        (known.length(), missing.map(one => one.stringify()))
      }
      for record in records {
        guard record.head is Field(of_~, name~) else { continue }
        let kind = of_.word()
        let (before, missing) = known(kind)
        assert_true(missing[0].contains("\"\{name}\""), msg=missing[0])
        let set = ["set", ids[kind], name, "--value"]
        let allowed = record.values("value")
        if !allowed.is_empty() {
          assert_eq(felix.refused([..set, "none of them"]).code, NotAllowed)
        }
        let value = allowed.get(0).unwrap_or("8 米")
        let quote = if record.values("quoted").is_empty() {
          []
        } else {
          assert_eq(felix.refused([..set, value]).code, Unquoted)
          ["--quote", "报价单带上", ..source]
        }
        ok([..set, value, ..quote]) |> ignore
        assert_eq(known(kind).0, before + 1)
        let found = ok([
          "list",
          kind,
          "--stage",
          stages[stages.length() - 1],
          "--field",
          "\{name}=\{value}",
        ])
        assert_true(
          found
          is {
            "listed": [{ "deals": [{ "reached": Array(reached), .. }], .. }],
            ..
          } &&
          reached.length() == stages.length(),
          msg=found.stringify(),
        )
        // Of two given, both must hold, whichever comes last.
        let other = if allowed.is_empty() {
          Some("not \{value}")
        } else {
          allowed.get(1)
        }
        if other is Some(other) {
          assert_true(
            ok([
              "list",
              kind,
              "--field",
              "\{name}=\{other}",
              "--field",
              "\{name}=\{value}",
            ])
            is { "listed": [], .. },
          )
        }
      }
      assert_eq(
        felix.refused(["set", "li-na", "undeclared", "--value", "x"]).code,
        NoField,
      )
      ok(["pending"]) |> ignore
      ran["reviewed"] = ()
      world.review()
      for
        args in [
          ["promises"],
          ["quiet"],
          ["search", "x"],
          ["check"],
          ["fmt"],
          ["sync"],
        ] {
        ok(args) |> ignore
      }
      guard ok(["fact", "acme", "--text", "y"])
        is { "undo": [String(undo)], .. } else {
        fail("no undo")
      }
      let words = undo.split(" ").map(word => word.to_owned()).to_array()
      ok(words[1:7].to_owned()) |> ignore
      // It has no store.
      ran["offload"] = ()
      assert_eq(felix.refused(["offload"]).code, NoStore)
      for command in manual().paths(served=one => !(one is Help)) {
        let name = command.1[1:].to_owned()
        assert_true(ran.contains(name), msg=name)
      }
    })
  }
}
