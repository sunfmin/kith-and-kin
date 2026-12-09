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
    #|```
    #|
    #|Two members never add to the same file, so their work merges without conflict. A record is in the file its header says: a profile in the file of its id, a `collect` in its member's, a journal's record in the month of its date, in the file of the member who wrote it, who is also its `by`.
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
    #|In the others, an indented line is a field, its name and then its value to the end of the line, or a comment. A field that takes several values is written once for each.
    #|
    #|Blanks at the end of a line, and around a quotation or a value, are not part of it.
    #|
    #|## The kinds
    #|
    #|{table:kinds}
    #|
    #|An `<id>` is lowercase ASCII letters, digits and `-`, and one id names one member, person, company or deal. A `<promise>` is `P`, then lowercase letters and digits. A `<date>` is `YYYY-MM-DD`. `talk`, `fact` and `promise` have at least one line of text.
    #|
    #|A deal's stage, the open promises and who is quiet are computed from the records, never written. Of two records of one day, the later is the one whose file, then line, comes later.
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
    #|{"seq":2,"line":"message","id":"7312346","at":"2026-12-09T02:01:00Z","sender":{"id":"wxid_abc123","name":"张伟"},"kind":"voice","text":"","fields":{"length_ms":2100}}
    #|{"seq":3,"line":"file","of":"7312346","sha256":"e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855","size":0,"content_type":"audio/mpeg","name":"voice.mp3"}
    #|{"seq":4,"line":"transcript","of":"7312346","text":"报价单发我","by":"whisper"}
    #|{"seq":5,"line":"recalled","of":"7312345"}
    #|```
    #|
    #|- `message`: `id`, the channel's, a string, or `null` for one it gave none, which no `source` can name; `at`, when it was sent, in UTC; `sender`, `null` for a notice of the channel's own; `kind`; `text`, what it says, `""` for nothing; and, where the kind has more, `fields`, an object of the kind's own. All but `fields` mean the same for every channel.
    #|- `file`: the bytes of the message `of`, which are at `media/<first two of sha256>/<sha256>`, unless they are too large for git (`git-limit`, [format](help:format)).
    #|- `transcript`: what was said in the message `of`, and `by`, who or what wrote it down.
    #|- `recalled`: its sender took the message `of` back. The message stays.
    #|
    #|A line about a message is in that message's month, whenever it was added. A message synced late has an earlier `at` and a later `seq`, so `reviewed` names a `seq`, never a time.
  ),
)
