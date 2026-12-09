# WeChat is read through `wxread`, and registered chats alone

`wxread` is the one way to WeChat. It finds the keys, opens the databases and parses the messages, and it names the fix of what fails; this tool passes that on. A second reader of the databases here would break with each WeChat version twice. The keys stay `wxread`'s: it takes them from the environment, and this tool neither takes nor stores one.

The messages of a chat are read only after the member whose chat it is registered it, and only within its days. WeChat holds a person's whole private life, and a ledger is shared for good. So the `wxread` commands that answer for every chat at once, `watch` and `search`, are not used, though following new messages with them would be simpler.

Felix, 2026-12-09, on the issue: 「集成 wxread 的相关内容，可以按照 wxread 这个命令提供的帮助集成一下」.

## Consequences

- No message, file or voice of an unregistered chat is read. `kith-and-kin candidates` shows such chats by name and id, from WeChat's list of chats, and stores nothing.
- A chat is read again some days back on each run, since a message can be synced late or taken back; what is held is never added twice.
- Felix decided the same day that a ledger may later ask for suggestions: an unregistered chat's latest messages read for the agent to judge, and never stored. It will be off unless the ledger asks, and without it the first consequence holds.
