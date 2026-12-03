# AI contributions

This project accepts AI-assisted contributions under these rules.

- **Disclose.** Say in the PR that an AI tool helped, and which. Commits
  carry an `Assisted-by:` trailer.
- **A human is responsible.** Whoever opens the PR has read and understands
  every line, and answers review questions themselves.
- **Approved issues only.** Open an issue first; PRs for issues a maintainer
  hasn't accepted may be closed without review.
- **Tests are append-only.** Don't weaken, skip or re-baseline existing
  tests, snapshots or vectors to make a change pass. CI's `oracle-diff` job
  checks this.
- **Sensitive code is human-gated.** Changes to the paths in
  `.factory/frozen-paths` (e.g. signing or crypto code) need a maintainer's
  sign-off and the `spec-change` label.

## The factory

Maintainers run an automated agent, the
[factory](https://github.com/harlantwood/factory), on this repo. Its PRs
are drafts labeled `ai-generated`, start from a maintainer-approved plan, and
are merged only by a human maintainer. The factory never opens PRs on other
projects.
