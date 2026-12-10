# kith-and-kin

`kith-and-kin` keeps a team's relationships as plain text in a git repository they share: who each person is, what was said, what was promised and where each deal stands. It collects the WeChat chats each member registers, through `wxread`; an AI agent distils them into records, and every quotation is checked against the message it came from.

Its first reader is an AI agent. The files are the only store, as hledger's journal is: readable and editable without the tool.

## Use

`brew install sunfmin/tap/kith-and-kin` installs it, on macOS arm64.

`kith-and-kin --help` is the manual, and its only copy: it lists every command, and `kith-and-kin <command> --help` says what one reads, writes and answers. Every command answers one JSON object on stdout; `kith-and-kin doctor` says whether this machine can run it.

Collecting WeChat needs `wxread` (`brew install sunfmin/tap/wxread`) on the Mac where the member is logged in. Looking at an image WeChat keeps as `image/wxgf` needs `ffmpeg` (`brew install ffmpeg`).

An agent that works with the tool is sent to its help by [the skill](skills/kith-and-kin/SKILL.md).

## Develop

[The glossary](GLOSSARY.md) has the project's words, and `docs/adr` why it is as it is. `kith` reads and prints the `.kith` syntax, `ledger` holds the rules, the writes and the queries, and `wechat` reads what `wxread` answers, all three pure; `service` is all that touches files and runs git, `wxread`, curl and ffmpeg. `tests/contract` has the stand-ins the tests run in place of `wxread` and an S3 store.

`./gate.sh` is the definition of "may land": the same for a person and for factorium. How the tool is built is `tide-cli help all`.
