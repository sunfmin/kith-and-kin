///|
/// A member's clone on a Mac with WeChat: the stand-in `wxread` first on PATH,
/// its WeChat the file `state`. Beside the clone, a bare repository it syncs
/// to.
priv struct World {
  top : String
  felix : Clone
}

///|
/// A world where felix, in Shanghai, registered the chat with 李娜 and the
/// group, both from 2026-12-01, and fetched nothing yet.
async fn wechat(body : async (World) -> Unit) -> Unit {
  let exe = binary()
  @scratch.with_dir("wechat", async fn(scratch) {
    let top = @fs.realpath(scratch)
    let contract = @fs.realpath("tests/contract")
    @fs.mkdir("\{top}/bin")
    @fs.symlink(target="\{contract}/fake-wxread", "\{top}/bin/wxread")
    // WeChat is running.
    @fs.symlink(target="/usr/bin/true", "\{top}/bin/pgrep")
    let env = apart.copy()
    env["PATH"] = "\{top}/bin:\{@env.get_env_var("PATH").unwrap()}"
    env["FAKE_WXREAD"] = "\{top}/wechat.json"
    env["TZ"] = "Asia/Shanghai"
    let here : Clone = { exe, dir: top, env, }
    here.put("wechat.json", @fs.read_text("\{contract}/wechat.json"))
    here.git(["init", "-q", "--bare", "-b", "main", "hub"]) |> ignore
    let felix = { ..join(exe, "\{top}/hub", "felix"), env, }
    felix.ok(["init"]) |> ignore
    felix.ok(["member", "felix", "--name", "Felix"]) |> ignore
    felix.ok(["person", "li-na", "--name", "李娜", "--wechat", "wxid_lina"])
    |> ignore
    for chat in ["wxid_lina", "900@chatroom"] {
      felix.ok(["collect", "wechat", chat, "--from", "2026-12-01"]) |> ignore
    }
    body({ top, felix, })
  })
}

///|
/// Changes the stand-in's WeChat by a jq filter.
async fn World::change(self : World, filter : String) -> Unit {
  let state = "\{self.top}/wechat.json"
  let (code, out) = self.felix.spawn("jq", [filter, state])
  assert_eq(code, 0, msg=filter)
  // Whole at every moment, for a `wait` that reads it meanwhile.
  @fs.write_text("\{state}.new", out, create_mode=CreateOrTruncate)
  @fs.rename("\{state}.new", state, replace=true)
}

///|
/// The command lines `wxread` was run with, each joined by spaces, since the
/// last time this was asked.
async fn World::calls(self : World) -> Array[String] {
  let log = "\{self.top}/wechat.json.calls"
  guard @fs.exists(log) else { [] }
  let lines = @fs.read_lines(log)
  @fs.remove(log)
  [
    for line in lines => {
      let words : Array[String] = @json.from_json(@json.parse(line))
      words.join(" ")
    }
  ]
}

///|
/// The world with more in its environment.
fn World::with_env(self : World, more : Map[String, String]) -> World {
  let env = self.felix.env.copy()
  for name, value in more {
    env[name] = value
  }
  { ..self, felix: { ..self.felix, env, }, }
}

///|
/// The ledger's raw lines and the files of its media.
async fn World::collected(self : World) -> Map[String, String] {
  let files = self.felix.files()
  files.retain((path, _) => path.has_prefix("raw/") || path.has_prefix("media/"))
  files
}

///|
let lina_raw : String = "raw/wechat/felix/wxid_lina/2026-12.jsonl"

///|
let lina : String = "wechat:felix/wxid_lina"

///|
async test "fetch copies the registered chats alone, and again changes nothing" {
  wechat(world => {
    let { felix, .. } = world
    let dry = felix.ok(["fetch", "--dry-run"])
    assert_eq(world.collected(), Map([]))
    world.calls() |> ignore
    let first = felix.ok(["fetch"])
    assert_eq(first, dry)
    assert_true(
      first
      is {
        "changed": true,
        "chats": [
          { "chat": "wechat:felix/wxid_lina", "lines": 20, .. },
          { "chat": "wechat:felix/900@chatroom", "lines": 1, .. },
        ],
        "failed": [],
        "undo": Null,
        ..
      },
      msg=first.stringify(),
    )
    // The member's own days: 1 December begins at 16:00 UTC the day before,
    // and what was sent a second earlier is not read.
    let calls = world.calls()
    assert_eq(
      calls[0],
      "messages --chat wxid_lina --oldest-first --from 2026-11-30T16:00:00Z",
    )
    assert_true(
      calls.any(call => call.has_prefix("\{calls[0]} --cursor ")),
      msg=calls.join("\n"),
    )
    for call in calls {
      assert_true(
        call.has_prefix("file get ") ||
        call.contains("--chat wxid_lina ") ||
        call.contains("--chat 900@chatroom "),
        msg=call,
      )
    }
    let files = world.collected()
    inspect(
      felix.read("raw/wechat/felix/wxid_lina/2026-11.jsonl") +
      felix.read(lina_raw) +
      felix.read("raw/wechat/felix/900@chatroom/2026-12.jsonl"),
      content=(
        #|{"seq":1,"line":"message","id":"81","at":"2026-11-30T16:00:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"text","text":"下周见，报价单带上"}
        #|{"seq":2,"line":"message","id":"82","at":"2026-12-01T02:00:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"voice","text":"","fields":{"length_ms":2100,"transcription":null},"files":["82"]}
        #|{"seq":3,"line":"file","of":"82","file":"82","sha256":"2f0c357c21e737b0d165498494aed9a7439640afc67ae60eb6f0de62bbf4e28f","size":12,"content_type":"audio/mpeg","name":""}
        #|{"seq":4,"line":"message","id":"83","at":"2026-12-01T02:01:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"image","text":"","fields":{"name":"img1","md5":"m1"},"files":["83"]}
        #|{"seq":5,"line":"file","of":"83","file":"83","sha256":"df8169a280d94770ec2c5ddd5d16842aaa8fab5ed9d3a515de6cbe99a6288736","size":8,"content_type":"image/jpeg","name":""}
        #|{"seq":6,"line":"message","id":"84","at":"2026-12-01T02:02:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"image","text":"","fields":{"name":"img2","md5":"m2"},"files":["84"]}
        #|{"seq":7,"line":"message","id":"85","at":"2026-12-02T03:00:00Z","sender":{"id":"wxid_felix","name":"Felix"},"kind":"quote","text":"好的，周三","fields":{"text":"好的，周三","quoted":{"id":"81","sender":{"id":"wxid_lina","display_name":"李娜"},"excerpt":"下周见，报价单带上"}}}
        #|{"seq":8,"line":"message","id":"86","at":"2026-12-02T03:01:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"link","text":"年度报告\n一页","fields":{"to":"web_page","title":"年度报告","summary":"一页","url":"https://example.com/r","source":"Example"}}
        #|{"seq":9,"line":"message","id":"87","at":"2026-12-02T03:02:00Z","sender":{"id":"wxid_felix","name":"Felix"},"kind":"file","text":"报价单.pdf","fields":{"name":"报价单.pdf","stored_as":"报价单(1).pdf","size":8,"extension":"pdf"},"files":["87"]}
        #|{"seq":10,"line":"file","of":"87","file":"87","sha256":"86edbaa24831badfa0a8b04bb410141e2ee4182b6d0014493fe262a7a331c20b","size":8,"content_type":"application/pdf","name":"报价单.pdf"}
        #|{"seq":11,"line":"message","id":"x5dah46am2er80","at":"2026-12-03T01:00:00Z","sender":null,"kind":"system","text":"以上是打招呼的内容","fields":{"text":"以上是打招呼的内容"}}
        #|{"seq":12,"line":"message","id":"88","at":"2026-12-03T01:01:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"note","text":"会议记录","fields":{"items":[{"kind":"file","file":{"file_id":"note:88:0","size":5,"name":"","extension":"htm"},"sender":null,"at":null,"type":8},{"kind":"text","text":{"text":"会议记录"},"sender":null,"at":null,"type":1},{"kind":"image","image":{"file_id":"note:88:2","size":9},"sender":null,"at":null,"type":2},{"kind":"video","video":{"file_id":null},"sender":null,"at":null,"type":4}]},"files":["note:88:0","note:88:2"]}
        #|{"seq":13,"line":"file","of":"88","file":"note:88:0","sha256":"b0ce1a82db7de32dcb040d8b810b05752736534cac3341ce0ee526480b0ed5c3","size":4,"content_type":"text/html","name":""}
        #|{"seq":14,"line":"file","of":"88","file":"note:88:2","sha256":"f537e704b8e83b343f943dd01b0d0c84f2ecf7279967f8495f25438ccbd86ab5","size":8,"content_type":"image/png","name":""}
        #|{"seq":15,"line":"message","id":"89","at":"2026-12-04T01:00:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"voice","text":"收到","fields":{"length_ms":900,"transcription":"收到"},"files":["89"]}
        #|{"seq":16,"line":"file","of":"89","file":"89","sha256":"a7d6933610ce8364256e864384fc9d6bd1b70ba92fe982fe66c419d2376b9d88","size":12,"content_type":"audio/mpeg","name":""}
        #|{"seq":17,"line":"message","id":"90","at":"2026-12-04T01:01:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"sticker","text":"","fields":{"md5":"m3","url":"https://example.com/s"},"files":["90"]}
        #|{"seq":18,"line":"file","of":"90","file":"90","sha256":"610f5ae4d76e332636a17bd357fd6ce99029316a99d320280d4d77a746bf29e8","size":6,"content_type":"image/gif","name":""}
        #|{"seq":19,"line":"message","id":"91","at":"2026-12-04T01:02:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"video","text":"","fields":{"name":"vid1","seconds":3,"md5":"m4"},"files":["91"]}
        #|{"seq":20,"line":"file","of":"91","file":"91","sha256":"ac0c91c53a55c017a99fbb60fb67d50df1995fce4baf3778c2c3464d2f3133d2","size":8,"content_type":"video/mp4","name":""}
        #|{"seq":1,"line":"message","id":"501","at":"2026-12-02T05:00:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"forward","text":"聊天记录\n李娜: 周六?\nBo: [Photo]","fields":{"title":"聊天记录","messages":[{"sender":{"id":"wxid_lina","display_name":"李娜"},"at":null,"kind":"text","content":"周六?","type":1,"inside":null},{"sender":{"id":null,"display_name":"Bo"},"at":null,"kind":"image","content":"[Photo]","type":2,"inside":null}]}}
        #|
      ),
    )
    let again = felix.ok(["fetch"])
    assert_true(
      again is { "changed": false, "undo"? : None, .. },
      msg=again.stringify(),
    )
    assert_eq(world.collected(), files)
    // 7 days before the newest is before the first day, which holds.
    assert_eq(world.calls()[0], calls[0])
    felix.ok(["check"]) |> ignore
  })
}

///|
async test "a fetch killed anywhere is ended by the next as if never killed" {
  wechat(whole => {
    whole.felix.ok(["fetch"]) |> ignore
    let files = whole.collected()
    // Between storing a page's files and adding its lines; between two pages;
    // before the second chat.
    for kill in ["voice 89", "--cursor 8", "900@chatroom"] {
      wechat(world => {
        let killed = world.with_env({ "FAKE_WXREAD_KILL": kill })
        let (_, out) = killed.felix.spawn(killed.felix.exe, ["fetch"])
        assert_eq(out, "")
        let left = world.collected()
        assert_true(!left.is_empty() && left != files, msg=kill)
        if kill == "voice 89" {
          // image 88's bytes are there, and no line names them.
          assert_eq(left.values().filter(text => text == "image 88").count(), 1)
          assert_false(left.values().any(text => text.contains("note:88:2")))
        }
        world.felix.ok(["check"]) |> ignore
        world.felix.ok(["fetch"]) |> ignore
        assert_eq(world.collected(), files, msg=kill)
      })
    }
  })
}

///|
async test "a late message, a recall, a late file and late words are each added once" {
  wechat(world => {
    let { felix, .. } = world
    felix.ok(["fetch"]) |> ignore
    let before = felix.read(lina_raw)
    let november = "raw/wechat/felix/wxid_lina/2026-11.jsonl"
    let first = felix.read(november)
    world.change(
      (
        #|def recall($id; $of): {id: $id, sender: {id: "wxid_lina", display_name: "李娜"}, kind: "recall",
        #|  recall: {text: "\"李娜\" 撤回了一条消息", recalled: $of}, type: 10002, subtype: 0, content: "<sysmsg/>"};
        #|.messages.wxid_lina |= (map(
        #|    if .id == "81" then {at} + recall("81"; null)
        #|    elif .id == "84" then .image.file_present = true
        #|    elif .id == "82" then .voice.transcription = "周三下午三点"
        #|    else . end)
        #|  + [{at: "2026-12-04T02:00:00Z"} + recall(null; "86"), {at: "2026-12-04T02:01:00Z"} + recall("95"; null),
        #|     {id: "79", at: "2026-11-30T20:00:00Z", sender: null, kind: "text", text: {text: "late"}, type: 1, subtype: 0, content: "late"}])
        #|| .files["84"] = {text: "image 84", content_type: "image/jpeg"}
      ),
    )
    // Of the days before the last one, only that with a file to come is read.
    world.calls() |> ignore
    assert_true(
      felix.ok(["fetch", "--again", "1"])
      is { "chats": [{ "lines": 5, .. }, { "lines": 0, .. }], .. },
    )
    let reads = world
      .calls()
      .filter(call => call.contains("messages --chat wxid"))
    assert_eq(
      reads[0],
      "messages --chat wxid_lina --oldest-first --from 2026-12-01T00:00:00Z --to 2026-12-02T00:00:00Z",
    )
    assert_eq(felix.read(november), first)
    felix.ok(["fetch"]) |> ignore
    let after = felix.read(lina_raw)
    assert_true(after.has_prefix(before))
    inspect(
      felix.read(november)[first.length():].to_owned() +
      after[before.length():].to_owned(),
      content=(
        #|{"seq":26,"line":"recalled","of":"81"}
        #|{"seq":27,"line":"message","id":"79","at":"2026-11-30T20:00:00Z","sender":null,"kind":"text","text":"late"}
        #|{"seq":21,"line":"transcript","of":"82","text":"周三下午三点","by":"WeChat"}
        #|{"seq":22,"line":"file","of":"84","file":"84","sha256":"3297b8f650e44038f41b6082926f1a4588979e302aba175d78bdcdd3b4e08929","size":8,"content_type":"image/jpeg","name":""}
        #|{"seq":23,"line":"recalled","of":"86"}
        #|{"seq":24,"line":"message","id":"x1l6g5aedz83w0","at":"2026-12-04T02:00:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"recall","text":"\"李娜\" 撤回了一条消息","fields":{"text":"\"李娜\" 撤回了一条消息","recalled":"86"}}
        #|{"seq":25,"line":"message","id":"95","at":"2026-12-04T02:01:00Z","sender":{"id":"wxid_lina","name":"李娜"},"kind":"recall","text":"\"李娜\" 撤回了一条消息","fields":{"text":"\"李娜\" 撤回了一条消息","recalled":null}}
        #|
      ),
    )
    for args in [["fetch"], ["fetch", "--whole"]] {
      assert_true(felix.ok(args) is { "changed": false, .. })
    }
    assert_eq(felix.read(lina_raw), after)
    felix.ok(["check"]) |> ignore
    // What was taken back is there to be read, and says so.
    assert_true(
      felix.ok(["search", "报价单带上"])
      is { "messages": [{ "recalled": true, "kind": "text", .. }, ..], .. },
    )
  })
}

///|
async test "a member's fetch reads no chat that another registered" {
  wechat(world => {
    world.felix.ok(["sync"]) |> ignore
    let lin = {
      ..join(world.felix.exe, "\{world.top}/hub", "lin"),
      env: world.felix.env,
    }
    assert_eq(lin.refused(["fetch"]).code, NoMember)
    lin.ok(["member", "lin", "--name", "Lin"]) |> ignore
    assert_true(lin.ok(["fetch"]) is { "changed": false, "chats": [], .. })
    assert_eq(world.calls(), [])
  })
}

///|
async test "nothing after a chat's last day is read" {
  wechat(world => {
    let { felix, .. } = world
    felix.ok([
      "collect", "wechat", "wxid_lina", "--from", "2026-12-01", "--until", "2026-12-02",
    ])
    |> ignore
    felix.ok(["fetch"]) |> ignore
    assert_true(
      world.calls()[0].has_suffix(
        "--from 2026-11-30T16:00:00Z --to 2026-12-02T16:00:00Z",
      ),
    )
    assert_true(felix.ok(["search", "打招呼"]) is { "total": 0, .. })
    assert_true(felix.ok(["search", "年度报告"]) is { "total": 1, .. })
  })
}

///|
async test "a file too large, one WeChat lacks and one that breaks stop nothing else" {
  wechat(world => {
    let { felix, .. } = world
    felix.put("ledger.kith", felix.read("ledger.kith") + "  git-limit  1 MiB\n")
    felix.ok(["fmt"]) |> ignore
    world.change(
      (
        #|.files["91"] = {zeros: 1048577, content_type: "video/mp4"}
        #|| .files["90"] = {broken: "the CDN answers 404: send the sticker again"}
      ),
    )
    felix.ok(["collect", "wechat", "wxid_gone", "--from", "2026-12-01"])
    |> ignore
    let fetched = felix.ok(["fetch"])
    guard fetched
      is {
        "chats": [{ "lines": 19, .. }, { "lines": 1, .. }, { "lines": 0, .. }],
        "failed": [
          { "what": "wechat:felix/wxid_lina/90", "error": String(sticker), .. },
          { "what": "wechat:felix/wxid_gone", "error": String(gone), .. },
        ],
        ..
      } else {
      fail(fetched.stringify())
    }
    assert_true(sticker.contains("send the sticker again"), msg=sticker)
    assert_true(gone.contains("`wxread chats` lists the chats"), msg=gone)
    async fn lists(store : Bool) {
      let listed = felix.ok(["missing"])
      guard listed
        is {
          "missing": {
            "messages": [
              { "source": "wechat:felix/wxid_lina/90", .. },
              { "source": "wechat:felix/wxid_lina/84", .. },
            ],
            "fix": String(open),
            ..
          },
          "waiting": {
            "messages": [{ "source": "wechat:felix/wxid_lina/91", .. }],
            "fix": String(wait),
            ..
          },
          ..
        } else {
        fail(listed.stringify())
      }
      assert_true(open.contains("open the message in WeChat"))
      assert_true(wait.contains("offload"))
      assert_eq(wait.contains("add a `store`"), !store)
    }

    lists(false)
    let sent = felix.ok(["sync"])
    assert_true(sent is { "left": [{ "size": 1048577, .. }], .. })
    let out = "\{world.top}/out"
    let of_ = n => felix.refused(["file", "\{lina}/\{n}", "--out", out])
    assert_eq(of_(84).code, NoFile)
    assert_eq(of_(81).code, NoFile)
    assert_eq(of_(7).code, Unknown)
    // A note carries several: one is named.
    assert_true(of_(88).message.contains("note:88:0`, `note:88:2"))
    let note = felix.ok([
      "file",
      "\{lina}/88",
      "--file",
      "note:88:2",
      "--out",
      out,
    ])
    assert_true(note is { "content_type": "image/png", .. })
    assert_eq(@fs.read_text(out), "image 88")
    // A member with no copy is told who can bring it.
    let lin = join(felix.exe, "\{world.top}/hub", "lin")
    let fault = lin.refused(["file", "\{lina}/91", "--out", out])
    assert_eq(fault.code, NoFile)
    felix.put(
      "ledger.kith",
      felix.read("ledger.kith") +
      "\nstore\n  endpoint  https://s3.example.com\n  region    r\n  bucket    b\n",
    )
    lists(true)
  })
}

///|
/// The secret of the store, with what a shell, curl's configuration and JSON
/// each read in their own way.
let secret : String = "s3cr3t/+\"\\'x"

///|
/// Runs `body` with an S3-compatible store beside the world, configured in
/// nothing yet: its fields for `ledger.kith`, and the world with its
/// credentials.
async fn World::stored(
  self : World,
  body : async (World, String) -> Unit,
  fault~ : String = "",
) -> Unit {
  let dir = "\{self.top}/s3"
  @fs.mkdir(dir)
  let fake = @fs.realpath("tests/contract/fake-s3")
  @async.with_task_group(group => {
    let (stdin, hold) = @process.write_to_process()
    defer hold.close()
    group.spawn_bg(() => {
      @process.run(fake, [dir, "bucket"], stdin=Shared(stdin), extra_env={
        "FAKE_S3_KEY": "AKID",
        "FAKE_S3_SECRET": secret,
        "FAKE_S3_FAULT": fault,
      })
      |> ignore
    })
    @async.with_timeout(20000, () => {
      while !@fs.exists("\{dir}/port") {
        @async.sleep(20)
      }
    })
    let port = @fs.read_text("\{dir}/port")
    body(
      self.with_env({
        "CURL_CA_BUNDLE": "\{dir}/cert.pem",
        "KITH_STORE_ACCESS_KEY_ID": "AKID",
        "KITH_STORE_SECRET_ACCESS_KEY": secret,
      }),
      "\nstore\n  endpoint  https://127.0.0.1:\{port}\n  region    r1\n  bucket    bucket\n  prefix    team/one\n",
    )
  })
}

///|
/// Configures the store of these fields.
async fn World::configure(self : World, store : String) -> Unit {
  self.felix.put("ledger.kith", self.felix.read("ledger.kith") + store)
}

///|
/// What a command writes of each file the chat with 李娜 keeps, by its
/// message.
async fn World::read_back(self : World) -> Array[String] {
  let out = "\{self.top}/out"
  [
    for id in ["82", "83", "87", "89", "90", "91"] => {
      self.felix.ok(["file", "\{lina}/\{id}", "--out", out]) |> ignore
      @fs.read_text(out)
    }
  ]
}

///|
let bytes : Array[String] = [
  "mp3 sound 82", "image 83", "%PDF-1.7", "mp3 sound 89", "GIF89a", "video 91",
]

///|
async test "with a store and without, the lines are the same and the files move" {
  wechat(plain => {
    plain.felix.ok(["fetch"]) |> ignore
    let files = plain.collected()
    let raw = files.copy()
    raw.retain((path, _) => path.has_prefix("raw/"))
    let media = [ for path, _ in files if path.has_prefix("media/") => path ]
    media.sort()
    assert_eq(media.length(), 8)
    let in_store = async fn(world : World) {
      [
        for path in media => {
          @fs.read_text("\{world.top}/s3/bucket/team/one/\{path}")
        }
      ]
    }
    wechat(world => {
      world.stored((world, store) => {
        world.configure(store)
        assert_eq(world.felix.ok(["doctor"]), {
          "ledger": world.felix.dir,
          "member": "felix",
          "wxread_keys": null,
          "findings": [],
        })
        world.felix.ok(["fetch"]) |> ignore
        assert_eq(world.collected(), raw)
        assert_eq(in_store(world), [ for path in media => files[path] ])
        assert_eq(world.read_back(), bytes)
      })
    })
    // Git first, then a store.
    plain.felix.ok(["sync"]) |> ignore
    assert_eq(plain.read_back(), bytes)
    plain.stored((world, store) => {
      assert_eq(world.felix.refused(["offload"]).code, NoStore)
      world.configure(store)
      let dry = world.felix.ok(["offload", "--dry-run"])
      assert_eq(world.collected(), files)
      // An object cut short is there, and is not the file: it is put again.
      let here : Clone = { ..world.felix, dir: world.top, }
      here.put("s3/bucket/team/one/\{media[0]}", "cut")
      let moved = world.felix.ok(["offload"])
      assert_eq(moved, dry)
      assert_true(moved is { "changed": true, "undo": Null, .. })
      assert_eq(world.collected(), raw)
      assert_eq(in_store(world), [ for path in media => files[path] ])
      assert_eq(world.read_back(), bytes)
      assert_true(world.felix.ok(["offload"]) is { "changed": false, .. })
      assert_true(world.felix.ok(["fetch"]) is { "changed": false, .. })
      world.felix.ok(["sync"]) |> ignore
      assert_false(
        world.felix.git(["ls-tree", "-r", "HEAD"]).contains("media/"),
      )
    })
  })
}

///|
async test "a store that keeps other bytes, or refuses, loses no file" {
  wechat(world => {
    world.felix.ok(["fetch"]) |> ignore
    let files = world.collected()
    world.stored(fault="corrupt", (world, store) => {
      world.configure(store)
      let fault = world.felix.refused(["offload"])
      assert_eq(fault.code, StoreFailed)
      assert_true(fault.message.contains("other bytes"), msg=fault.message)
      let wrong = world.with_env({ "KITH_STORE_SECRET_ACCESS_KEY": "wrong" })
      let fault = wrong.felix.refused(["offload"])
      assert_true(
        fault.message.contains("SignatureDoesNotMatch"),
        msg=fault.message,
      )
      assert_true(wrong.felix.ok(["doctor"]) is { "findings": [_], .. })
      let none = world.with_env({ "KITH_STORE_SECRET_ACCESS_KEY": "" })
      assert_eq(none.felix.refused(["fetch"]).code, NoStore)
      assert_eq(world.collected(), files)
    })
  })
}

///|
async test "the store's secret is in no argument, answer, log or file" {
  wechat(world => {
    world.stored((world, store) => {
      // Every program the binary runs writes its arguments down first.
      let log = "\{world.top}/argv"
      for program in ["curl", "git", "shasum", "date", "cp"] {
        let (_, path) = world.felix.spawn("which", [program])
        let shim = "\{world.top}/bin/\{program}"
        @fs.write_text(
          shim,
          "#!/bin/sh\nprintf '%s\\n' \"\{program} $*\" >>'\{log}'\nexec \{path.trim()} \"$@\"\n",
          create_mode=CreateOrTruncate,
        )
        @fs.chmod(shim, 0o755)
      }
      // One file that git holds already, for `offload`: the bytes `media`.
      let sha256 = "721c9525ade2ea8903d343ef25cf68b9bf4ab0aad56bb7b01fbe48d09bc7fcf4"
      world.felix.put(@ledger.media_path(sha256), "media")
      world.configure(store)
      let said = StringBuilder()
      for
        args in [
          ["fetch"],
          ["doctor"],
          ["missing"],
          ["file", "\{lina}/83", "--out", "\{world.top}/out"],
          ["offload"],
          ["sync"],
        ] {
        for wrong in [false, true] {
          let more = if wrong {
            { "KITH_STORE_ACCESS_KEY_ID": "AKID2" }
          } else {
            Map([])
          }
          let ran = @process.run(
            world.felix.exe,
            args,
            cwd=world.felix.dir,
            extra_env=world.with_env(more).felix.env,
            stdin=Empty,
            stdout=Collect,
            stderr=Collect,
            accepted_exit_code=_ => true,
          )
          said.write_string(ran.stdout_text() + ran.stderr_text())
        }
      }
      let argv = @fs.read_text(log)
      assert_true(argv.contains("--upload-file") && argv.contains("git push"))
      assert_true(said.to_string().contains("\"changed\":true"))
      for part in [secret, "s3cr3t"] {
        assert_false(argv.contains(part))
        assert_false(said.to_string().contains(part))
        let (code, found) = world.felix.spawn("grep", [
          "-rlF",
          "-e",
          part,
          world.top,
        ])
        assert_eq((code, found), (1, ""))
      }
    })
  })
}

///|
async test "a round: fetch, transcript, pending, a talk that quotes it, reviewed, sync" {
  wechat(world => {
    let { felix, .. } = world
    felix.ok(["fetch"]) |> ignore
    // 89 has WeChat's own words.
    let voices = felix.ok(["untranscribed"])
    guard voices
      is {
        "untranscribed": [
          { "source": String(voice), "files": [{ "kept": Object(_), .. }], .. },
        ],
        ..
      } else {
      fail(voices.stringify())
    }
    assert_eq(voice, "\{lina}/82")
    // A page at a time, to the end.
    let mut seen = 0
    while true {
      let page = felix.ok(["pending", "--limit", "8"])
      guard page is { "pending": Array(chats), "left": Number(left, ..), .. } else {
        fail(page.stringify())
      }
      assert_true(chats.length() > 0 || left == 0)
      if chats.is_empty() {
        break
      }
      for chat in chats {
        guard chat
          is {
            "chat": String(id),
            "seq": Number(seq, ..),
            "reviewed": Number(reviewed, ..),
            "messages": Array(messages),
            ..
          } else {
          fail(chat.stringify())
        }
        assert_true(reviewed < seq && !messages.is_empty())
        seen += (seq - reviewed).to_int()
        felix.ok(["reviewed", id, "\{seq.to_int()}"]) |> ignore
      }
    }
    assert_eq(seen, 21)
    let words = "周三下午三点，带上报价单"
    let said = ["transcript", voice, "--text", words, "--by", "whisper"]
    let dry = felix.ok([..said, "--dry-run"])
    assert_true(felix.ok(["pending"]) is { "pending": [], .. })
    assert_eq(felix.ok(said), dry)
    assert_true(
      dry is { "changed": true, "added_to": String(file), "undo": Null, .. } &&
      file == lina_raw,
    )
    assert_true(felix.ok(said) is { "changed": false, "added_to": Null, .. })
    assert_true(felix.ok(["untranscribed"]) is { "untranscribed": [], .. })
    let page = felix.ok(["pending", "--chat", lina])
    guard page
      is {
        "pending": [
          {
            "seq": Number(seq, ..),
            "messages": [
              { "source": String(source), "transcripts": [String(heard)], .. },
            ],
            ..
          },
        ],
        "left": 0,
        ..
      } else {
      fail(page.stringify())
    }
    assert_eq((source, heard), (voice, words))
    felix.ok([
      "talk", "li-na", "--text", "约了周三", "--quote", "带上报价单", "--source",
      source,
    ])
    |> ignore
    felix.ok(["reviewed", lina, "\{seq.to_int()}"]) |> ignore
    assert_true(felix.ok(["sync"]) is { "changed": true, "left": [], .. })
    assert_true(felix.ok(["pending"]) is { "pending": [], "left": 0, .. })
    // Another member reads it all, and writes no line of felix's chat.
    let lin = join(felix.exe, "\{world.top}/hub", "lin")
    lin.ok(["member", "lin", "--name", "Lin"]) |> ignore
    assert_eq(lin.refused(said).code, NotYours)
    assert_true(lin.ok(["pending"]) is { "pending": [], .. })
    assert_true(lin.ok(["untranscribed"]) is { "untranscribed": [], .. })
  })
}

///|
async test "candidates are the chats not registered, by name and id alone" {
  wechat(world => {
    let { felix, .. } = world
    let all : Json = {
      "candidates": [
        { "chat": "wxid_secret", "name": "Private" },
        { "chat": "77@chatroom", "name": "Hiking" },
      ],
    }
    assert_eq(felix.ok(["candidates"]), all)
    assert_true(
      felix.ok(["candidates", "--limit", "1"]) is { "candidates": [_], .. },
    )
    assert_true(world.calls().all(call => call.has_prefix("chats --no-recent")))
    assert_eq(world.collected(), Map([]))
  })
}

///|
async test "what keeps wxread from answering is passed on, with its fix" {
  wechat(world => {
    let { felix, .. } = world
    let keys = world.with_env({ "FAKE_WXREAD_FAULT": "keys" })
    let (code, out) = keys.felix.spawn(felix.exe, ["fetch"])
    assert_eq(code, 1)
    assert_true(
      out.contains("wxread_failed") && out.contains("run `sudo wxread keys`"),
      msg=out,
    )
    // Two accounts: the environment says which is the member's.
    world.change(
      (
        #|.accounts += ["wxid_other_9"] | .findings = [{problem: "no keys", fix: "run `sudo wxread keys`"}]
      ),
    )
    async fn findings(world : World) {
      let answer = world.felix.ok(["doctor"])
      guard answer is { "findings": Array(findings), .. } else { fail("none") }
      findings.map(finding => finding.stringify())
    }

    let found = findings(world)
    assert_eq(found.length(), 2)
    assert_true(
      found[0].contains("wxread: no keys") &&
      found[0].contains("sudo wxread keys"),
    )
    assert_true(
      found[1].contains("wxid_other_9") &&
      found[1].contains("KITH_WECHAT_ACCOUNT"),
    )
    let chosen = world.with_env({ "KITH_WECHAT_ACCOUNT": "wxid_felix_1a2b" })
    assert_eq(findings(chosen).length(), 1)
    let wrong = world.with_env({ "KITH_WECHAT_ACCOUNT": "wxid_typo" })
    assert_eq(findings(wrong).length(), 2)
    world.calls() |> ignore
    chosen.felix.ok(["fetch"]) |> ignore
    assert_true(
      world.calls().all(call => call.contains("--account wxid_felix_1a2b")),
    )
    // No wxread at all.
    let (_, git) = felix.spawn("which", ["git"])
    let bare = "\{world.top}/bare"
    @fs.mkdir(bare)
    @fs.symlink(target=git.trim(), "\{bare}/git")
    @fs.symlink(target="/bin/date", "\{bare}/date")
    let none = world.with_env({ "PATH": bare })
    assert_eq(none.felix.refused(["fetch"]).code, NoWxread)
    assert_eq(none.felix.refused(["candidates"]).code, NoWxread)
  })
}

///|
async test "wxread's keys come from a file WXREAD_KEYS_FILE names, else WXREAD_KEYS" {
  wechat(world => {
    // The stand-in opens nothing without these keys.
    world.change(".keys = \"K\"")
    let file = "\{world.top}/keys.json"
    @fs.write_text(file, "K", create_mode=CreateOrTruncate)
    let keyed = async fn(env : Map[String, String], given : String?) {
      let world = world.with_env(env)
      world.calls() |> ignore
      world.felix.ok(["fetch"]) |> ignore
      let calls = world.calls()
      assert_false(calls.is_empty())
      for call in calls {
        match given {
          Some(file) => assert_true(call.contains("--keys \{file}"), msg=call)
          None => assert_false(call.contains("--keys"), msg=call)
        }
      }
      world.felix.ok(["doctor"])
    }
    // Only the variable: wxread reads it from the environment.
    let answer = keyed({ "WXREAD_KEYS": "K", "WXREAD_KEYS_FILE": "" }, None)
    assert_true(
      answer is { "wxread_keys": "WXREAD_KEYS", "findings": [], .. },
      msg=answer.stringify(),
    )
    // Only the file: wxread is given it, on every call.
    let answer = keyed(
      { "WXREAD_KEYS": "", "WXREAD_KEYS_FILE": file },
      Some(file),
    )
    assert_true(
      answer is { "wxread_keys": "WXREAD_KEYS_FILE", "findings": [], .. },
      msg=answer.stringify(),
    )
    // A file that is not there is named, never the keys.
    let gone = world.with_env({
      "WXREAD_KEYS": "K",
      "WXREAD_KEYS_FILE": "\{world.top}/gone.json",
    })
    let answer = gone.felix.ok(["doctor"])
    assert_true(
      answer is { "wxread_keys": "WXREAD_KEYS_FILE", "findings": [_], .. } &&
      answer.stringify().contains("gone.json") &&
      !answer.stringify().contains("\"K\""),
      msg=answer.stringify(),
    )
    assert_eq(gone.felix.refused(["candidates"]).code, WxreadFailed)
    // Neither: doctor says so.
    let none = world.with_env({ "WXREAD_KEYS": "", "WXREAD_KEYS_FILE": "" })
    assert_true(
      none.felix.ok(["doctor"]) is { "wxread_keys": Null, "findings": [_], .. },
    )
  })
}

///|
async test "a wxread too old to list chats alone is answered with the upgrade" {
  wechat(world => {
    world.change(".release = \"0.1.19\"")
    for args in [["wait", "--timeout", "1"], ["candidates"]] {
      let fault = world.felix.refused(args)
      assert_eq(fault.code, WxreadFailed)
      assert_true(
        fault.message.contains("older than \{@service.wxread_release}"),
        msg=fault.message,
      )
      assert_true(
        fault.fix.contains("brew upgrade sunfmin/tap/wxread"),
        msg=fault.fix,
      )
    }
  })
}

///|
async test "a wxread too old to write an MP3 is named with its upgrade" {
  wechat(world => {
    world.change(".release = \"0.1.20\"")
    let fetched = world.felix.ok(["fetch"])
    guard fetched
      is {
        "failed": [
          { "what": "wechat:felix/wxid_lina/82", "error": String(error), .. },
          { "what": "wechat:felix/wxid_lina/89", .. },
        ],
        ..
      } else {
      fail(fetched.stringify())
    }
    assert_true(
      error.contains("older than \{@service.wxread_release}"),
      msg=error,
    )
    assert_true(error.contains("brew upgrade sunfmin/tap/wxread"), msg=error)
  })
}

///|
async test "a voice message WeChat keeps as Opus or SILK is kept as an MP3" {
  for head in ["#!OPUS_RAW_V1", "#!SILK_V3"] {
    wechat(world => {
      let { felix, .. } = world
      world.change(".files[\"82\"].text = \"\{head}bytes\"")
      let fetched = felix.ok(["fetch"])
      guard fetched is { "failed": [], .. } else { fail(fetched.stringify()) }
      let calls = world.calls().filter(call => call.has_prefix("voice 82 "))
      assert_true(
        calls.length() == 1 && calls[0].contains(" --format mp3 "),
        msg=calls.join("\n"),
      )
      let out = "\{world.top}/voice.mp3"
      let got = felix.ok(["file", "\{lina}/82", "--out", out])
      guard got is { "content_type": String(got), .. } else {
        fail(got.stringify())
      }
      assert_eq(got, "audio/mpeg", msg=head)
      assert_eq(@fs.read_text(out), "\{head}bytes")
      let files = world.collected()
      assert_true(felix.ok(["fetch"]) is { "changed": false, .. })
      assert_eq(world.collected(), files)
      felix.ok(["check"]) |> ignore
    })
  }
}

///|
async test "a voice message kept as a WAV before stays, and is not fetched again" {
  wechat(world => {
    let { felix, .. } = world
    felix.ok(["fetch"]) |> ignore
    // What a fetch before MP3 kept of voice message 82: a WAV.
    let wav = "RIFF sound 82"
    let sha = "6a1d7006594a573bd2fcc1466698e2005e692df509fa5fd0872450d05f33f265"
    let mp3 = "2f0c357c21e737b0d165498494aed9a7439640afc67ae60eb6f0de62bbf4e28f"
    felix.put(
      lina_raw,
      felix
      .read(lina_raw)
      .replace(
        old="\"sha256\":\"\{mp3}\",\"size\":12,\"content_type\":\"audio/mpeg\"",
        new="\"sha256\":\"\{sha}\",\"size\":13,\"content_type\":\"audio/wav\"",
      ),
    )
    @fs.remove("\{felix.dir}/media/2f/\{mp3}")
    felix.put("media/6a/\{sha}", wav)
    felix.ok(["check"]) |> ignore
    let files = world.collected()
    world.calls() |> ignore
    assert_true(felix.ok(["fetch"]) is { "changed": false, .. })
    assert_eq(world.collected(), files)
    assert_false(world.calls().any(call => call.has_prefix("voice ")))
    let out = "\{world.top}/voice.wav"
    assert_true(
      felix.ok(["file", "\{lina}/82", "--out", out])
      is { "content_type": "audio/wav", .. },
    )
    assert_eq(@fs.read_text(out), wav)
  })
}

///|
async test "a voice message WeChat keeps as Opus or SILK falls back to --raw" {
  for
    kept in [
      ("#!OPUS_RAW_V1", "audio/opus"),
      ("#!SILK_V3", "audio/silk"),
      ("\\u0002#!SILK_V3", "audio/silk"),
    ] {
    let (head, content_type) = kept
    wechat(world => {
      let { felix, .. } = world
      world.change(
        ".files[\"82\"] = {text: \"\{head}\\u0001bytes\", raw_only: true}",
      )
      let fetched = felix.ok(["fetch"])
      guard fetched is { "failed": [], .. } else { fail(fetched.stringify()) }
      let out = "\{world.top}/voice.bin"
      let got = felix.ok(["file", "\{lina}/82", "--out", out])
      guard got is { "content_type": String(got), .. } else {
        fail(got.stringify())
      }
      assert_eq(got, content_type, msg=head)
      felix.ok(["check"]) |> ignore
    })
  }
}

///|
async test "an image kept as wxgf is written as a PNG, or as kept with --raw" {
  wechat(world => {
    let { felix, .. } = world
    // What WeChat for Mac 4 gives of image 83: `wxgf`, then an HEVC stream.
    let card = @fs.realpath("tests/media/card.wxgf")
    world.change(
      ".files[\"83\"] = {copy: \"\{card}\", content_type: \"image/wxgf\"}",
    )
    felix.ok(["fetch"]) |> ignore
    let sha = "b4063e4b69e3a59388ac6e951fd34df58ed4352d82995c0e8452eb716f07ad57"
    let wxgf = @fs.read_binary(card)
    let out = "\{world.top}/card.png"
    let got = felix.ok(["file", "\{lina}/83", "--out", out])
    assert_true(
      got
      is {
        "content_type": "image/png",
        "raw_content_type": "image/wxgf",
        "sha256": String(got_sha),
        ..
      } &&
      got_sha == sha,
      msg=got.stringify(),
    )
    assert_true(
      @fs.read_binary(out) is [.. b"\x89PNG\r\n\x1a\n", ..],
      msg="not a PNG",
    )
    assert_false(
      @fs.readdir(world.top).any(name => name.has_prefix("card.png.")),
    )
    let raw = "\{world.top}/card.wxgf"
    assert_true(
      felix.ok(["file", "\{lina}/83", "--raw", "--out", raw])
      is { "content_type": "image/wxgf", "raw_content_type": "image/wxgf", .. },
    )
    assert_eq(@fs.read_binary(raw), wxgf)
    // Where no ffmpeg runs, the fix says what does.
    let env = felix.env.copy()
    env["PATH"] = "\{world.top}/bin:/usr/bin:/bin"
    let lacking = { ..felix, env, }.refused(["file", "\{lina}/83", "--out", out])
    assert_eq(lacking.code, NoFile)
    assert_true(lacking.fix.contains("--raw"), msg=lacking.fix)
  })
}
