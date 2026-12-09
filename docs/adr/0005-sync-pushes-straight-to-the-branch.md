# `sync` pushes straight to the branch

In the first version `kith-and-kin sync` commits, rebases and pushes to the branch's upstream, with no pull request and no CI. The check runs on the member's machine instead, before the commit and again on what the pull brought. The tool is built for macOS arm64 only, and the hosted runner of AtomGit, where the team's ledger is, is Ubuntu x64: CI there could not run it.

Felix accepted this on 2026-12-09, in the planning conversation.

## Consequences

- A commit pushed around the tool can be bad. The next member's `sync` finds it, names the commit, and pushes nothing.
- A ledger may share its repository with other files. `sync` commits only the ledger's, and leaves the others, changed or staged, as they are: it makes the rebased commits without the working tree, and checks them before the branch moves.
- It speaks plain git and no host's API, so a ledger can be anywhere.
- With a build for Linux x64, the same check could run in CI; that is when to decide this again.
