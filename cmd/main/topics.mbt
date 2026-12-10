///|
/// A kind of record as the format's topic lists it: its header, what it says
/// and its fields.
struct Form(@kith.Kind)

///|
impl @help.Table for Form with fn code(self) {
  self.0.form()
}

///|
impl @help.Table for Form with fn help(self) {
  let fields = self.0
    .fields()
    .map(field => {
      let many = match (field.required, field.many) {
        (true, true) => "one or more"
        (true, false) => "required"
        (false, true) => "any number"
        (false, false) => "optional"
      }
      "\n- `\{field.name}`, \{many}: \{field.help}"
    })
    .join("")
  self.0.says() + (if fields == "" { "" } else { "\n" + fields })
}

///|
let format_topic : @help.Topic = @help.Topic::new(
  @core.format_topic,
  (
    #|A ledger is a directory of plain text files in one git repository, readable and editable without the tool: this is the one manual of its `.kith` files; [raw](help:raw) is that of its raw files.
    #|
    #|## Its files
    #|
    #|```text
    #|ledger.kith                          how the ledger is kept; marks its root
    #|members/<id>.kith                    a member, and the chats they collect
    #|people/<id>.kith
    #|companies/<id>.kith
    #|deals/<id>.kith
    #|journal/<YYYY>/<MM>/<member>.kith    the records one member wrote of one month
    #|raw/<channel>/<member>/<chat>/<YYYY-MM>.jsonl
    #|media/<first two of sha256>/<sha256>
    #|wiki/<name>.md                       pages of what the chats taught, by topic
    #|```
    #|
    #|Two members never add to the same file, so their work merges without conflict. A record is in the file its header says: a profile in the file of its id, a `collect` or an `aside` in its member's, a journal's record in the month of its date, in the file of the member who wrote it, who is also its `by`.
    #|
    #|## A record
    #|
    #|A header line, then lines indented under it. A blank line ends it.
    #|
    #|```kith
    #|; A comment begins with `;`, on a line of its own, here or in a record.
    #|person zhang-wei
    #|  name     张伟
    #|  company  acme
    #|  wechat   wxid_abc123
    #|
    #|collect wechat wxid_abc123 by felix from 2026-12-01
    #|
    #|2026-12-09 talk zhang-wei by felix
    #|  谈了年度合同，预算要等一月批
    #|  \
    #|  \source of the delay: the bank
    #|  > 一月预算下来我们就签
    #|  source wechat:felix/wxid_abc123/7312345
    #|
    #|2026-12-09 promise P12ab felix -> zhang-wei due 2026-12-15
    #|  发报价单
    #|
    #|2026-12-14 done P12ab
    #|```
    #|
    #|In the records dated first, the journal's, an indented line is one of:
    #|
    #|- `> <words>`: a quotation, on one line, character for character as it is in the text or a transcript of one of the record's sources. Words on several lines are several quotations.
    #|- `source <channel>:<member>/<chat>/<message id>`: a message the record comes from, in the raw files that member collected. A record may have several; one with none (a phone call, a meeting) quotes nothing.
    #|- `; <comment>`.
    #|- Anything else: a line of the record's text. One that would read as one of the above, that is blank, or that begins with a space or a `\`, has one `\` written before it.
    #|
    #|In a `set` there is one more, `= <value>`, and a line of its text that begins with `=` has the `\` too.
    #|
    #|In the others, an indented line is a field, its name and then its value to the end of the line, or a comment. A field that takes several values is written once for each.
    #|
    #|Blanks at the end of a line, and around a quotation or a value, are not part of it.
    #|
    #|## The kinds
    #|
    #|{table:kinds}
    #|
    #|An `<id>` is lowercase ASCII letters, digits and `-`, and one id names one member, person, company or deal. A `<promise>` is `P`, then lowercase letters and digits. A `<date>` is `YYYY-MM-DD`, and a `<time>` `YYYY-MM-DDThh:mm` with its offset from UTC, `+08:00` or `Z`. `talk`, `fact` and `promise` have at least one line of text.
    #|
    #|## Fields of your own
    #|
    #|A ledger declares what its team wants known, in its own words, and the stages it works by: none are the tool's.
    #|
    #|```kith
    #|ledger
    #|  stage  first-call
    #|  stage  成交
    #|
    #|field person 来源
    #|  purpose  How they first heard of us.
    #|  value    朋友介绍
    #|  value    other
    #|  quoted   yes
    #|```
    #|
    #|`kith-and-kin set zhang-wei 来源 --value 朋友介绍 …` then writes:
    #|
    #|```kith
    #|2026-12-09 set zhang-wei 来源 by felix
    #|  = 朋友介绍
    #|  > 老陈推荐我来的
    #|  source wechat:felix/wxid_abc123/7312345
    #|```
    #|
    #|The last `set` of a field is its value, and the earlier ones stay as its history.
    #|
    #|A deal's stage, a declared field's value, the open promises and who is quiet are computed from the records, never written. Of two records of one day, the later is the one whose file, then line, comes later.
    #|
    #|## Its layout
    #|
    #|`kith-and-kin fmt` gives a file the one layout: one blank line between records, words one space apart, two spaces before an indented line, a record's values in one column. It keeps every comment and the order of every line.
  ),
)

///|
let raw_topic : @help.Topic = @help.Topic::new(
  "raw",
  (
    #|A raw file holds a month of one chat's messages as the channel gave them, one JSON object a line: only the tool writes it, and it is only ever appended to.
    #|
    #|It is `raw/<channel>/<member>/<chat>/<YYYY-MM>.jsonl`, the month that of the message's `at`, in UTC. Every line has `seq`, 1 upward through all the months of the chat, never reused, and `line`, which says what it is:
    #|
    #|```jsonl
    #|{"seq":1,"line":"message","id":"7312345","at":"2026-12-09T02:00:00Z","sender":{"id":"wxid_abc123","name":"张伟"},"kind":"text","text":"一月预算下来我们就签"}
    #|{"seq":2,"line":"message","id":"7312346","at":"2026-12-09T02:01:00Z","sender":{"id":"wxid_abc123","name":"张伟"},"kind":"voice","text":"","fields":{"length_ms":2100},"files":["7312346"]}
    #|{"seq":3,"line":"file","of":"7312346","file":"7312346","sha256":"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855","size":0,"content_type":"audio/mpeg","name":""}
    #|{"seq":4,"line":"transcript","of":"7312346","text":"报价单发我","by":"whisper"}
    #|{"seq":5,"line":"recalled","of":"7312345"}
    #|```
    #|
    #|- `message`: `id`, the channel's, or, where it gave none, `x` and letters made of what the message says; `at`, when it was sent, in UTC; `sender`, `null` for a notice of the channel's own; `kind`; `text`, what a person would read of it, `""` for nothing; where the kind has more, `fields`, an object of the kind's own; and, where it carries files, `files`, the channel's id of each. All but `fields` mean the same for every channel.
    #|- `file`: the bytes of `file`, one of the `files` of the message `of`. They are at `media/<first two of sha256>/<sha256>`: in the `store` of `ledger.kith`, under its prefix, or without one in git, unless they are larger than `git-limit` ([format](help:format)). `kith-and-kin file` writes them to a path from wherever they are.
    #|- `transcript`: what was said in the message `of`, and `by`, who or what wrote it down.
    #|- `recalled`: its sender took the message `of` back. The message stays.
    #|
    #|A line about a message is in that message's month, whenever it was added. A message synced late has an earlier `at` and a later `seq`, so `reviewed` names a `seq`, never a time.
    #|
    #|## WeChat's
    #|
    #|`kind` and `fields` are what `wxread messages --help` says of each kind, without the message's XML. `text` is a text, a quote's reply, a link's title and summary, a file's name, what WeChat heard in a voice message, what each message of a forward says, or a notice as WeChat shows it. A message taken back before it was fetched is there only as the notice WeChat left, of kind `recall`. A voice message's file is an MP3 (`audio/mpeg`), or, kept before MP3, a WAV (`audio/wav`); one `wxread` cannot decode is as WeChat keeps it (`audio/silk`, `audio/opus`).
    #|
    #|## A message in an answer
    #|
    #|`kith-and-kin pending`, `search`, `missing` and `untranscribed` answer a message with all that its lines say:
    #|
    #|```json
    #|{"source": "wechat:felix/wxid_abc123/7312346", "chat": "wechat:felix/wxid_abc123", "seq": 2, "at": "2026-12-09T02:01:00Z", "sender": "张伟", "kind": "voice", "text": "", "files": [{"file": "7312346", "kept": {"sha256": "e3b0…", "size": 0, "content_type": "audio/mpeg", "name": ""}}], "transcripts": ["报价单发我"], "recalled": false}
    #|```
    #|
    #|`source` is what `--source` takes; `kept` is `null` for a file that is not kept yet. Its `fields` are in the raw file alone.
  ),
)

///|
let round_topic : @help.Topic = @help.Topic::new(
  "round",
  (
    #|A round takes what was said in WeChat into records the team shares: you do it whenever there may be something new.
    #|
    #|Before the first: `kith-and-kin doctor` has no finding, and the member chose the chats, from `kith-and-kin candidates`, and agreed to each `kith-and-kin collect`.
    #|
    #|1. `kith-and-kin sync`, to have what the others wrote.
    #|2. `kith-and-kin fetch`. Tell the member each `failed`, with its fix.
    #|3. `kith-and-kin untranscribed`. For each message whose file is kept: `kith-and-kin file <source> --out <path>`, transcribe it with what you have (one that takes only WAV needs the MP3 converted first), then `kith-and-kin transcript <source> --text <words> --by <what wrote them>`. Done when each one left has no file, or no words in it.
    #|4. `kith-and-kin pending`. Read the page. Look at each image of it whose file is kept, a business card, a screenshot or a photo of a document among them, with `kith-and-kin file <source> --out <path>`, and at a file that matters. When one holds words or facts worth keeping, write them down first, `kith-and-kin transcript <source> --text <words> --by <what read them>`, then record what it says, a card's title, company, phone or address, as step 5 does any message's: its `--source` the image's message, its `--quote` word for word from that transcript.
    #|5. Write what the page came to: a `talk`, `fact`, `promise`, `done` or `stage`, each with a `--source` for every message it comes from, and a `--quote` for words that matter as they were said. Small talk needs no record. Beside them, in the same round:
    #|   - A person with no profile gets one first, `kith-and-kin person`.
    #|   - A message that gives a person's phone, email, company or WeChat id puts it on their profile, `kith-and-kin person <id> --phone … --email … --company … --wechat …`, not in a `fact` alone. A field given replaces all its values: give the ones they had too, as `kith-and-kin show` answers them in `fields`.
    #|   - A message that gives the value of a field `ledger.kith` declares, one `kith-and-kin show` answers in `known` or `missing`, is recorded with `kith-and-kin set`, with its `--source`, and its `--quote` where the field is `quoted`.
    #|6. `kith-and-kin reviewed <chat> <seq>` for each chat of the page, with the page's `seq`. Back to 4 until `pending` is empty.
    #|7. When `fetch` or `pending` answered `wiki_opportunities`, a chat worth wiki pages: for each, create its pages or update them, as [wiki](help:wiki) says. A large group's know-how goes there, not into a record per message.
    #|8. `kith-and-kin sync`.
    #|
    #|## Beside someone who answers people
    #|
    #|Wait, rather than go round, while a member answers people on WeChat: a message wakes you, you draft, they send.
    #|
    #|1. `kith-and-kin sync`, then `kith-and-kin wait`. Act on what it answers:
    #|   - `chat`: transcribe its voice messages as in 3 above. `kith-and-kin show` the person, for what is known and what is `missing`. Draft the reply for the member, who alone sends it. Then steps 5 and 6 above, with `kith-and-kin set` for each field they gave a value of.
    #|   - `reminder`: tell the member, with what you prepared for it; once it is done, `kith-and-kin done`.
    #|   - `candidate`: `kith-and-kin glance` it, then suggest it to the member or set it aside.
    #|   - `nothing`: nothing to do.
    #|2. `kith-and-kin sync` after each chat.
    #|3. `kith-and-kin wait --next <next>` with the `next` of the answer before, and act again. On a refusal, tell the member its fix.
    #|
    #|What to say, and who counts as one for the ledger, is the team's own: their skill says it, not this manual.
    #|
    #|## When it stops
    #|
    #|Stopped anywhere, begin again at 1: each step takes up what is left. What `kith-and-kin missing` lists, only a person at WeChat can bring: tell the member when a file there matters.
  ),
)

///|
let wiki_topic : @help.Topic = @help.Topic::new(
  @ledger.wiki_topic,
  (
    #|The wiki is pages of Markdown in the ledger, beside its records: what the team's chats taught, by topic. You write them; the tool finds the chats worth them, checks their sources, searches and syncs them.
    #|
    #|## Its files
    #|
    #|```text
    #|wiki/SCHEMA.md     how this team writes its pages: their topics, and how one is laid out
    #|wiki/INDEX.md      every page, and each chat the pages hold, up to which raw line
    #|wiki/<topic>.md    one topic: troubleshooting, places, vendors, …
    #|```
    #|
    #|Only `wiki/<name>.md` is the wiki's: `kith-and-kin sync` commits it with the ledger's files, `kith-and-kin check` checks its sources and `kith-and-kin search` finds its lines. Another file in `wiki/` is none of the ledger's.
    #|
    #|## A record or a page
    #|
    #|- Who a person, a company or a deal is, what was said with them, promised or done: records in the journal, as [round](help:round) says.
    #|- What anyone may want again, whoever said it: how to fix a fault, the places worth going to, the vendors and what they charge, what a trade taught: a page.
    #|
    #|A large group is mostly the second: its pages keep the journal for what the team itself did.
    #|
    #|## A source for every fact
    #|
    #|Every fact a page takes from a chat cites its message, `<channel>:<member>/<chat>/<message id>`, as a record's `source` does:
    #|
    #|```markdown
    #|- The inverter resets with the red switch under the seat (wechat:felix/123@chatroom/7312345).
    #|```
    #|
    #|`kith-and-kin check` names each that is no message of the raw files, `no_source`, at its page and line. Write in the page's own words: a page says what many messages came to, and copies none.
    #|
    #|## The index
    #|
    #|`wiki/INDEX.md` lists the pages, and has, for each chat they hold, a line that names it and `seq` with the last raw line they hold of it:
    #|
    #|```markdown
    #|- `wechat:felix/123@chatroom` seq 33993: [troubleshooting](troubleshooting.md), [campsites](campsites.md)
    #|```
    #|
    #|From it, `kith-and-kin fetch` and `kith-and-kin pending` answer `wiki_opportunities`, `[]` for none:
    #|
    #|```json
    #|{"chat": "wechat:felix/123@chatroom", "kind": "create", "stats": {"messages": 33993, "senders": 170, "locations": 67, "files": 4, "latest_seq": 35120, "indexed_seq": 0}, "why": "…", "next": "kith-and-kin help wiki"}
    #|```
    #|
    #|- `create`: a chat the index names nowhere, with {const:wiki_messages} messages or more from {const:wiki_senders} senders or more, or with {const:wiki_shared} locations and files shared or more.
    #|- `update`: a chat the index names whose raw files go on past its `seq`, `indexed_seq`, to `latest_seq`. A chat named with no `seq` holds none of it yet.
    #|
    #|## Create
    #|
    #|1. Read `wiki/SCHEMA.md`; with none, write it first: the topics this team keeps, and how a page is laid out.
    #|2. Survey the chat in its raw files, `raw/<channel>/<member>/<chat>/`, a month at a time ([raw](help:raw)): what is asked again and again, the places and the files shared. `kith-and-kin search` finds a topic's messages across it.
    #|3. Choose 3 to 5 topics, each a page `wiki/<topic>.md`, or add to the pages there are.
    #|4. Go through the raw files topic by topic, and write each page from what they say, each fact with its source.
    #|5. In `wiki/INDEX.md`, a line for each new page, and the chat's line, with `seq` its `latest_seq`.
    #|6. `kith-and-kin check`, then `kith-and-kin sync`.
    #|
    #|## Update
    #|
    #|1. Read the chat's raw lines after `indexed_seq`, to `latest_seq`.
    #|2. Fold what is new into the pages it belongs to: rewrite a fact that changed, add one that is new, each with its source; never append the messages as they came. A new topic gets its page, and its line in the index.
    #|3. Move the chat's `seq` in the index to `latest_seq`.
    #|4. `kith-and-kin check`, then `kith-and-kin sync`.
    #|
    #|The wiki's `seq` is its own: `kith-and-kin reviewed` says how far a chat was read for records, and moves no page.
  ),
)
