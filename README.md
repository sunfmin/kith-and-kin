# kith-and-kin

`kith-and-kin` keeps a team's relationships as plain text in a git repository they share: who each person is, what was said, what was promised and where each deal stands. It collects the WeChat chats each member registers, through `wxread`; an AI agent distils them into records, and every quotation is checked against the message it came from.

Its first reader is an AI agent. The files are the only store, as hledger's journal is: readable and editable without the tool.

## Use

On macOS arm64, `brew install sunfmin/tap/kith-and-kin` installs it.

On Windows, PowerShell installs it with `wxread` beside it, from [sunfminag/homebrew-tap](https://atomgit.com/sunfminag/homebrew-tap), whose README says the rest:

```powershell
irm https://atomgit.com/sunfminag/homebrew-tap/releases/download/latest/install.ps1 | iex
```

or it alone: `& ([scriptblock]::Create((irm https://atomgit.com/sunfminag/homebrew-tap/releases/download/latest/install.ps1))) kith-and-kin`.

`kith-and-kin --help` is the manual, and its only copy: it lists every command, and `kith-and-kin <command> --help` says what one reads, writes and answers. Every command answers in words on stdout or, with `--json`, in one JSON object; `kith-and-kin doctor` says whether this machine can run it.

Collecting WeChat needs `wxread` (`brew install sunfmin/tap/wxread` on a Mac) on the computer where the member is logged in to WeChat, and the keys of WeChat's databases: `wxread keys --help` says how to get them, at the QR screen before logging in. Keep them in a file only you can read and name it in `WXREAD_KEYS_FILE`, rather than in a variable every process sees; `kith-and-kin fetch --help` says the rest. Looking at an image WeChat keeps as `image/wxgf` needs `ffmpeg` (`brew install ffmpeg`).

An agent that works with the tool is sent to its help by [the skill](skills/kith-and-kin/SKILL.md).

## Develop

[The glossary](GLOSSARY.md) has the project's words, and `docs/adr` why it is as it is. `kith` reads and prints the `.kith` syntax, `ledger` holds the rules, the writes and the queries, and `wechat` reads what `wxread` answers, all three pure; `service` is all that touches files and runs git, `wxread`, curl and ffmpeg. `tests/contract` has the stand-ins the tests run in place of `wxread` and an S3 store.

One agent directs the work with `ringmaster` in one directory on one branch. The director runs `./gate.sh` once and pushes the default branch when it passes. File a GitHub issue for work left for later.

For build instructions, run `tide-cli help all`. Release only when the owner asks, using `packaging/release.sh` and the `sunfmin/homebrew-tap` workflow.
