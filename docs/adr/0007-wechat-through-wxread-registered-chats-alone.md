# WeChat is read through `wxread`, and registered chats alone

`wxread` is the one way to WeChat. It finds the keys, opens the databases and parses the messages, and it names the fix of what fails; this tool passes that on. A second reader of the databases here would break with each WeChat version twice. The keys stay `wxread`'s: it takes them from the environment, or from the file the environment names (`WXREAD_KEYS_FILE`, passed on as `--keys`), and this tool neither takes nor stores one.

Unless the ledger asks for suggestions, the messages of a chat are read only after the member whose chat it is registered it, and only within its days. WeChat holds a person's whole private life, and a ledger is shared for good. So the `wxread` commands that answer for every chat at once, `watch` and `search`, are not used, though following new messages with them would be simpler.

A ledger asks with `suggest yes` in `ledger.kith`, a line the whole team sees in git. An unregistered chat's latest messages are then read, one chat at a time, for the agent to judge whether to suggest it, and are never stored: the people worth registering are often the ones nobody has named yet, and a name alone does not tell. Felix decided this on 2026-12-09.

Felix, the same day, on reading WeChat: 「集成 wxread 的相关内容，可以按照 wxread 这个命令提供的帮助集成一下」.

## Consequences

- Without `suggest yes`, no message, file or voice of an unregistered chat is read. `kith-and-kin candidates` shows such chats by name and id, from WeChat's list of chats, and stores nothing.
- With it, the messages go to whatever model the agent runs on. `kith-and-kin glance` is the one command that reads them, and its help says so.
- A chat that was set aside is not read again, or not before its day. The record of it is in the member's file, so the team sees the chat's id.
- `kith-and-kin wait` asks `wxread` for the list of chats again and again in place of following every message: a process every few seconds is the price of reading no other chat.
- A chat is read again some days back on each run, since a message can be synced late or taken back; what is held is never added twice.

