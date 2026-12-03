//! CLI transcripts: every `tests/cmd/*.md` and `tests/cmd/*.toml` runs as a test.
//!
//! Copy to `crates/<cli-crate>/tests/cli_transcripts.rs`; needs `trycmd` as a
//! dev-dependency. Run: `cargo test -p <cli-crate> --test cli_transcripts`.
//! One case: `cargo test -p <cli-crate> --test cli_transcripts -- cli_transcripts trycmd=first-note`.
//!
//! Expected output is the spec. When a case fails, fix the code. Never run
//! `TRYCMD=overwrite`: approving new output is a human's call.
//!
//! The env below is for `notes`, a made-up CLI. Point your CLI's data-dir
//! variable at a relative path, and pin or clear every variable that could
//! leak in from a developer's shell (the project's conventions list them).

#[test]
fn cli_transcripts() {
    trycmd::TestCases::new()
        // Relative, so each case gets its own data dir inside its sandbox (the
        // `<case>.out/` dir turns the sandbox on). Never the developer's real data.
        .env("NOTES_HOME", "home")
        // A developer's NOTES_NOTEBOOK must not leak in; "default" is what a fresh home uses.
        .env("NOTES_NOTEBOOK", "default")
        .env("NO_COLOR", "1")
        .case("tests/cmd/*.md")
        .case("tests/cmd/*.toml");
}
