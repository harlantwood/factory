# A new user's first note

Text outside code blocks is ignored by trycmd, so transcripts double as docs.
`first-note.out/` (only a `.keep`) turns on the sandbox: commands run in a
temp copy of `first-note.in/`, and `NOTES_HOME=home` (set by the harness)
lands inside it.

This case is a model, written for `notes`, a made-up note-taking CLI. It
won't pass against your binary as-is: copy its shape, not its contents.

A fresh home has no notes, and `list` prints nothing:

```console
$ notes list

$ notes add --title "Buy milk" --tag errands
{"id":"[..]","title":"Buy milk","tags":["errands"],"created":"[..]"}

```

Pin the timestamp so the output is deterministic. The ID is a hash of the
note, so a fixed input gives a fixed ID:

```console
$ notes add --title "Call Sam" --created 2026-01-01T00:00:00Z
{"id":"8e21b07c4d93","title":"Call Sam","tags":[],"created":"2026-01-01T00:00:00Z"}

```

Malformed values are usage errors: exit 2, message on stderr (merged here):

```console
$ notes add --title "Call Sam" --created yesterday
? 2
error: invalid value 'yesterday' for '--created <TIME>': [..]

For more information, try '--help'.

```

trycmd runs no shell, so `notes export | notes import` becomes a fixture
file. `shared.json` was exported on another machine with a fixed timestamp,
so its outputs are exact:

```console
$ notes check shared.json
{"id":"3f9a1c7e5b20","valid":true}

$ notes import shared.json
{"id":"3f9a1c7e5b20","added":true}

$ notes import shared.json
{"id":"3f9a1c7e5b20","added":false}

$ notes list --tag food
{"id":"3f9a1c7e5b20","title":"Ramen places","tags":["food"],"created":"2026-01-01T00:00:00Z"}

```

Runtime errors exit 1 and name the file:

```console
$ notes import missing.json
? 1
error: opening missing.json: [..]

```

`...` on its own line skips any number of lines:

```console
$ notes list --help
List notes, newest first[..]
...

```
