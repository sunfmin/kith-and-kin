---
name: kith-and-kin
description: Use when reading or writing a team's relationship ledger kept with `kith-and-kin` (`.kith` files): who a person or company is, what was said in their WeChat chats, open promises, where a deal stands; or when collecting WeChat chats, transcribing their voice messages, or distilling them into records, or a large group's know-how into wiki pages; or when working beside a member who answers people on WeChat, woken by each message or promise due.
---

# kith-and-kin

Run `kith-and-kin --help` first: it is the manual, and its only copy. Run `kith-and-kin <command> --help` before a command's first run, and `kith-and-kin doctor` first on a new host.

To take in what is new in WeChat, follow `kith-and-kin help round`: sync, fetch, transcribe the voice messages, read what is pending and look at its images, transcribing the words a card or screenshot holds, write records with their sources and put the phones, emails and fields they give on profiles, mark it reviewed, build or update the wiki pages of each chat in `wiki_opportunities` (`kith-and-kin help wiki`), sync. Done when `kith-and-kin pending` is empty, no `wiki_opportunities` are left, and the last sync pushed.

To work beside a member who answers people on WeChat, follow its section "Beside someone who answers people": `kith-and-kin wait` blocks until there is something to act on; act on it, then run it again with the `next` it answered. You draft; the member sends.

Register a chat only when the member whose chat it is names it: everyone with the ledger can read it, for good.
