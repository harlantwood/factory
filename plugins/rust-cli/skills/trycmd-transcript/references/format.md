# trycmd format reference (trycmd 1.2)

Source: the trycmd 1.2.1 crate docs and `src/schema.rs`.

## `.md` / `.trycmd` cases

- Only fenced blocks tagged `console` or `trycmd` run. Blocks tagged
  `ignore`, or in any other language (`sh`, `json`), are skipped. That makes
  `sh` the right tag for pipelines kept as documentation.
- `$ ` starts a command and `> ` continues it. The line is split with shlex,
  so quote arguments that contain spaces: `$ trust key show "my key"`.
- Leading `KEY=value` words set env for that command:
  `$ TRUST_KEY=bob trust atom -t x`.
- `? <status>` sets the expected exit: a number, or `success` (default),
  `failed`, `interrupted`, `skipped`.
- Everything up to the next `$` or the fence is the expected **stdout and
  stderr merged**. Use a `.toml` case to check the streams separately.
- The first word is the binary name and resolves to the crate's `[[bin]]`
  (`trust`).
- `<case>.in/` is the working directory. A `<case>.out/` dir (or
  `fs.sandbox = true`) makes trycmd copy `.in/` to a temp dir first. All
  commands in one `.md` share that sandbox, in order.
- Files in `<case>.out/` other than `.keep` are compared with the sandbox
  afterwards. For example, `first-rating.out/home/atoms.ndjson` would assert the
  store's contents.

## `.toml` cases

```toml
bin.name = "trust"
args = ["lens", "--topic", "sushi"]   # or one string: args = "lens --topic sushi"
status.code = 0                       # or: status = "success" | "failed"
stdin = "..."                         # or a <case>.stdin file
stdout = "..."                        # or a <case>.stdout file (absent = not checked)
stderr = ""                           # empty string asserts nothing on stderr
stderr-to-stdout = false
binary = false                        # true: no newline/path normalization
timeout = "10s"
fs.sandbox = true
fs.cwd = "sub/dir"                    # relative to the sandbox / .in dir
env.add = { TRUST_KEY = "bob" }
env.remove = ["TRUST_KEY"]
env.inherit = false                   # start from an empty environment
```

## Wildcards and variables

| Token | Matches |
|---|---|
| `[..]` | any characters within one line (non-greedy) |
| `...` (alone on a line) | any number of lines |
| `[EXE]` | `.exe` on Windows, nothing elsewhere (CI runs Windows too) |
| `[ROOT]` | the sandbox root |
| `[CWD]` | the working directory inside it |
| `[YOUR_VAR]` | whatever the harness registers with `insert_var` |

Register fixture identities once in the harness, so transcripts read like prose:

```rust
trycmd::TestCases::new()
    .insert_var("[FRIEND]", "did:key:z6MkiFx3YexsZgpWm4AZDVjNS5Zzh938m3qEdPApjE4VjMx1")
    .unwrap()
    // ...
```

Then `$ trust lens [FRIEND] --topic sushi` won't work: vars apply to
*output*, not to commands. Write the literal DID in the command and
`[FRIEND]` in the expected output.

## Workflow commands

```sh
cargo test -p trustgraph-cli --test cli_transcripts                                     # all cases
cargo test -p trustgraph-cli --test cli_transcripts -- cli_transcripts trycmd=lens        # filter by file name
TRYCMD=dump cargo test -p trustgraph-cli --test cli_transcripts                          # actual output to dump/ (read, then delete; never commit)
```

`TRYCMD=overwrite` rewrites expected output in place. **Human only.**

## Gotchas found on trust

- Output ends with `\n`, so put a blank line before the closing fence.
  Otherwise the expected text lacks the final newline and the case fails.
- clap wraps `--help` to the terminal width (`wrap_help` is on). Under test
  there is no TTY, so match the first words of a help line plus `[..]` rather
  than the full wrapped text.
- `trust` refuses to read a TTY stdin, but under trycmd stdin is never a TTY.
  Without a `.stdin` file, input commands see empty input and fail with
  `error: stdin: no input`, exit 1.
- `trust key new` output contains a random DID. Sign fixtures with a fixed key
  outside the test, and commit only the signed credential, never a secret key.

## insta for JSON

For core API output, or JSON whose shape matters more than its bytes:

```toml
# [workspace.dependencies]  (new dependency: needs-human-dep-review)
insta = { version = "1.49", features = ["json", "redactions"] }
```

```rust
#[test]
fn signed_atom_shape() {
    let signed = /* credential::sign_atom(...) or parse `trust atom --sign` stdout */;
    insta::assert_json_snapshot!(signed, {
        ".issuer" => "[did]",
        ".proof.verificationMethod" => "[did]#[key]",
        ".proof.proofValue" => "[proofValue]",
        ".proof.created" => "[created]",
    });
}
```

- Snapshots live in `snapshots/*.snap`, which the guard freezes. insta writes
  `.snap.new` for a new or changed snapshot, and a human runs
  `cargo insta review`.
- CI: `INSTA_UPDATE=no cargo insta test --unreferenced=reject` (the `auto`
  default already means `no` on CI).
