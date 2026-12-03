# Persona scenarios (model, for a made-up `notes` CLI)

These five personas are written for `notes`, a fictional note-taking CLI
(`notes add`, `list`, `export`, `import`, `check`, `notebook new|list|show`,
`remote login`; data in `NOTES_HOME`, notebook picked by `--notebook` or
`NOTES_NOTEBOOK`). They show the shape and the kinds of probes that find real
problems. A project writes its own, in the same shape, in a project skill.

Each persona has a **goal** (what the user wants, in their words), a
**start** state, **probes** (things the session must try, at least once each),
and the **promises** it checks (from the README or `--help`). Discover the
commands through `--help` the way the persona would; the hints are for when
you're stuck.

Simulate other people with separate homes in the same session:
`NOTES_HOME="$REC_ROOT/bob" rec notes list`. Multiple profiles in one home
work too: `notes notebook new work`, then `--notebook work`.

---

## 1. New user, first ten minutes

- **Goal:** "I heard about this tool. I want to jot down one note and see it
  again."
- **Start:** empty home, nothing but `notes` on PATH.
- **Probes:**
  - `notes` with no args, then `notes --help`. Do the examples make sense
    without reading the README? Is there a next step?
  - `notes info` before anything exists: does it say where things will go?
  - A command that needs setup **before** the setup (e.g. `notes list
    --notebook work` before `notebook new work`). Is the error actionable (U9)?
  - Values at and past the edges: `--created 2026-01-01T00:00:00Z`,
    `--created yesterday`, an empty `--title ""`. Is the accepted format
    explained?
  - Add a note without a tag, then `notes list --tag x`. Is it clear why it's
    missing?
  - `notes list --tag food`, then a tag with no notes. Empty output with
    exit 0 is a U20 judgment call; note how it felt.
- **Promises:** README Quick start, line by line, including which fields are
  required and which are optional.

## 2. Organizing: notebooks, tags, env vs. flags

- **Goal:** "I keep work and personal notes apart, and tag them so I can find
  them later."
- **Start:** one home with two notebooks (`default` and `work`), or two homes.
- **Probes:**
  - `notes notebook new work`, `notebook list`, `notebook show work`. How
    does the user find the names they already have?
  - `notes add --notebook work …` and `NOTES_NOTEBOOK=work notes add …`, and
    both at once with different values: which wins (U16)?
  - `notes list --tag food` across notebooks: does the filter apply to the
    whole result, as the README says?
  - Rename or delete a notebook that has notes, without and with `--force`
    (U21).
  - Terms: is it "notebook" everywhere in help, output and errors, or does
    "folder" or "collection" creep in (U23)?
- **Promises:** the README's description of notebooks, tags and the
  precedence of flags, env and defaults.

## 3. Importing someone else's export (and corrupted files)

- **Goal:** "A colleague sent me `shared.ndjson`. I want their notes in mine,
  and I don't want a damaged file to mess up my notes."
- **Start:** a colleague's home with notes. How do they export them?
- **Probes:**
  - The colleague runs `notes export > shared.ndjson`. Then
    `notes list --pretty > shared.json`: does `notes import` accept `list`
    output, or reject it (`unknown field`)? Is the right command
    discoverable (U19)?
  - `notes import shared.ndjson`, then the same again (`"added":false`).
  - The same data as pretty-printed JSON, as concatenated JSON on one line,
    with blank lines, and empty. Are all accepted forms accepted, and are the
    errors clear?
  - **A corrupted item in the middle** (edit one `body`, so its checksum no
    longer matches). What is stored, what is printed, and what is the exit
    code? Storing the items before the bad one, printing their results, then
    exiting 1 is a U4/U22 finding unless documented.
  - `notes check shared.ndjson` with one bad line: per-line results on
    stdout, exit 1.
  - Items with no checksum at all: accepted? Marked somehow?
- **Promises:** what the README says about import ("validated on the way
  in"), what `check` checks, and its exit codes.

## 4. Scripting and pipes power user

- **Goal:** "I want to script notes into a cron job and a `jq` pipeline,
  so I need clean streams and exit codes."
- **Start:** a home with a few dozen notes (generate them in a loop with `rec_sh`).
- **Probes:**
  - `notes list | jq -c 'select(.tags | index("food"))'` and `notes export | jq .id`.
  - `notes list | head -1`: exit 0 and nothing on stderr (broken pipe, U3).
  - `notes export | notes import`: the README's round trip, into a second home.
  - `notes import -` vs. `notes import` with no args (stdin) vs.
    `notes import file.json`.
  - `notes check` with nothing piped: errors instead of hanging (U15). Under
    `rec`, stdin is `/dev/null`, so this shows the empty-input path.
  - `2>/dev/null` on a failing command: stdout is empty or clean NDJSON (U1, U4).
  - `--pretty` on every command that outputs JSON, including any that print
    bare IDs.
  - Exit codes: usage error (2), runtime error (1), negative verdict from
    `check` (1), success (0).
- **Promises:** "JSON in, JSON out, one item per line. Commands pipe into each
  other and into `jq`." "Add `--pretty` to any command for readable output."

## 5. Moving machines (and secrets)

- **Goal:** "I'm getting a new laptop. I need to move my notes and my sync
  login safely, without leaking the token."
- **Start:** a home with notes and a remote login; a second empty home
  stands in for the new laptop.
- **Probes:**
  - `notes remote login` reads the token from stdin. Is there any path that
    takes it as a **flag** or env value, or prints it to stderr or logs (U13)?
  - Printing the token (if possible at all) needs an explicit command, and
    goes to stdout only. Does help warn you to keep it safe?
  - `notes export | NOTES_HOME=$REC_ROOT/new notes import`: same notes, same
    IDs on the new machine?
  - Log in again on the new machine without and with `--force`. Is the
    message clear (U21)?
  - Secret file permissions in the new home: `stat -c %a` (Linux) or
    `stat -f %Lp` (macOS) on the token file must give `600`.
  - Bad names: `notes notebook new "my notes"`, `notes notebook new ../evil`,
    `notes notebook show missing`. Each should exit non-zero with an
    actionable message (exit 2 for invalid names).
  - `notes info`, `notebook list` and `notebook show`: none of them may print
    secret material.
- **Promises:** what help says about the token and where it's stored, and
  that secret files are `0600`.

---

## After each persona

- Count: commands run, friction notes, and how many are bugs vs. friction.
- Every probe above has at least one `rec` line. If you skipped one, note why.
- If a probe found nothing, still promote its clean blocks: they're cheap
  regression tests.
