# kith-and-kin

The words of a tool that keeps a team's relationships as plain text in one git repository.

## The ledger

**Ledger**: the team's data repository: every file a member or the tool writes of the team's relationships. Never this repository, which holds the tool.
_Avoid_: database, store, CRM

**Record**: one header line and the lines indented under it; what every `.kith` file is made of.
_Avoid_: entry, item

**Profile**: the record that says who or what a member, a person, a company or a deal is. It is edited in place; git keeps what it said.
_Avoid_: contact, card

**Journal**: the dated records, each in the file of its month and of the member who wrote it.
_Avoid_: log, timeline

**Layout**: the one way a `.kith` file is spaced.
_Avoid_: style

**Fault**: one thing wrong, with the fix that mends it and, in a file, its place.
_Avoid_: error, violation

## Who and what

**Member**: one of the team, who writes the ledger. Their git email says who is running the tool.
_Avoid_: user, owner

**Person**: someone the team knows, who does not write the ledger.
_Avoid_: contact, customer

**Company**: an organization people belong to.
_Avoid_: account, organization

**Deal**: one piece of business with a company and its people, which moves through stages.
_Avoid_: opportunity, project

**Stage**: where a deal stands: the last one a record moved it to, among those the ledger lists.
_Avoid_: status, phase

**Field**: a thing the team wants to know of each person, company or deal, as the ledger declares it. Its value is the last one a record **set**; with none, the field is missing.
_Avoid_: attribute, property, custom field

## What the journal says

**Talk**: what a conversation came to.
_Avoid_: meeting, note

**Fact**: a thing worth remembering of a person or a company.
_Avoid_: note, tag

**Promise**: what a member or a person said they would do for another, perhaps by a day or a time. It is **open** until a `done` or a `drop` settles it, **due** from the start of its day or from its time, and **overdue** once that day or time is past.
_Avoid_: task, todo, follow-up

**Reminder**: an open promise of the member's own that came due, told to them.
_Avoid_: alarm, notification

**Reviewed**: a chat was read up to one line of its raw files, whether or not anything was worth a record.
_Avoid_: processed, read up to a time

**Pending**: said of a raw line after the last one reviewed, and of the message it is about.
_Avoid_: unread, new

**Contact**: a talk with a person, or a raw message with them; the last is how long they have been **quiet**.
_Avoid_: touch, interaction

## Where the words come from

**Channel**: a service messages come through, such as WeChat.
_Avoid_: platform, provider

**Chat**: one conversation of a channel as one member sees it, with a person or a **group**.
_Avoid_: room, thread

**Collect**: to copy a chat, whole and from a day on, into the ledger. Only the member whose chat it is can agree to it.
_Avoid_: import, scrape, sync

**Candidate**: a chat active lately that nobody registered or set aside, known by its name and id alone until the agent glances at it.
_Avoid_: suggestion

**Glance**: to read a candidate's latest messages once, to judge it, and keep none. Only where the ledger asks for suggestions.
_Avoid_: preview, peek

**Aside**: said of an unregistered chat that is not to be read or suggested, for good or through a day.
_Avoid_: ignored, blocked, muted

**Turn**: what others said in a chat since its member last spoke there, not reviewed yet. It is **ready** once the chat is still.
_Avoid_: burst, batch

**Fetch**: one run that copies what is new in the collected chats. Collect is the member's agreement; fetch is the work.
_Avoid_: pull, import, sync

**Media**: the files that messages carry, each kept once under the SHA-256 of its bytes.
_Avoid_: attachments, assets

**Store**: the S3-compatible service that keeps the media in place of git, where the ledger has one.
_Avoid_: bucket, remote, cloud

**Missing**: said of a file whose bytes the channel did not hold when its message was fetched, and of a field with no value.
_Avoid_: lost, broken

**Raw file**: a month of one collected chat as the channel gave it; it only grows.
_Avoid_: archive, dump

**Seq**: a raw line's number in its chat, in the order lines were added, not the order messages were sent.
_Avoid_: offset, index

**Recalled**: said of a message its sender took back. It stays in the raw file.
_Avoid_: deleted

**Transcript**: what was said in a message that is not text, written down by someone or something named.
_Avoid_: caption

**Source**: the raw message a record comes from.
_Avoid_: reference, link

**Quotation**: words of a source, character for character.
_Avoid_: excerpt, summary

**Distil**: to read a chat and write what it came to as records: an agent's work, never the tool's.
_Avoid_: summarize, extract

**Wiki**: pages of Markdown in the ledger of what the chats taught, by topic, each fact citing its source; an agent writes them, and its index says how far each chat is held in them.
_Avoid_: knowledge base, notes, docs

**Index**: the wiki's page INDEX.md: its list of pages and, for each chat they hold, the `seq` they hold it to.
_Avoid_: table of contents

**Opportunity**: a chat worth wiki pages: large enough and named nowhere in the index, to create; or grown past its `seq` there, to update.
_Avoid_: suggestion, candidate

**Sync**: to check the ledger, commit it, take in the others' work, check again and push.
_Avoid_: publish, upload
