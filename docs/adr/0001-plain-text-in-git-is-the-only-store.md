# Plain text in git is the only store

A team's relationships are kept as hledger keeps accounts: text files of defined formats, checked, in a git repository. There is no database, no index and no process that stays. A deal's stage, the open promises and the last contact are computed from the records each time they are asked for, so no stored copy can disagree with them, and every file can be read and mended without the tool.

Felix, 2026-12-09, in the planning conversation: 「存储很类似 hledger 这种。定义好各种记录的格式、文件格式。然后做检查。然后可以推送到 git 仓库里面」.

## Consequences

- Every query reads the whole ledger. If that grows slow, a cache must be one that can be deleted at any time and built again from the files.
- Each member writes a journal file of their own each month, so that two members' work merges without conflict.
