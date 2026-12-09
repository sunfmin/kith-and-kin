# Media is in an S3-compatible store, or in git, at the same paths

The files messages carry (images, videos, documents, voice) go to an S3-compatible store when `ledger.kith` has one, and into git when it has none. Either way a file is at `media/<first two of its SHA-256>/<SHA-256>`, under the store's prefix or in the ledger. A raw line names only the SHA-256, so it is the same wherever the bytes are, and moving them rewrites no line.

Felix, 2026-12-09, in the planning conversation: 「文件和音频可以自定义配置一个。S3 兼容的服务器」, and 「S3如果没配置的话，都放到 Git 里面，按照打算放 S3 的目录结构」.

A voice message is kept as the MP3 `wxread` encodes (`wxread voice --format mp3`), not as WeChat's SILK or Opus: a person can play an MP3 and most transcribers read it, and few programs open SILK. It was kept as a WAV until wxread could write an MP3, which is about an eighth of the size (50.0 s of speech: 2,406,272 bytes as WAV, 300,908 as MP3 at 48 kb/s); without a store each file stays in git's history for good. A transcriber that takes only WAV needs the MP3 converted first. Felix, 2026-12-09: 「支持 mp3 导出会不会更好？」.

A voice message kept already, as a WAV or as WeChat keeps it, stays as it is and is not fetched again: raw lines only grow. One `wxread` cannot decode is kept as WeChat keeps it (`--raw`).

## Consequences

- The bytes are stored before the line that names them is added: a run killed between the two leaves a file no line names, and the next run ends the same as one never killed.
- Without a store, a file over the ledger's limit stays on the machine that fetched it, its line in the ledger, until a store takes it.
- `kith-and-kin offload` removes a file from the working tree only after it read the same bytes back from the store. Git's history keeps every file ever pushed, and its size; making it smaller would rewrite what the team shares.
- The store's credentials come from the environment only, and reach no argument, log, answer or file. curl signs the requests and reads them on its stdin.
