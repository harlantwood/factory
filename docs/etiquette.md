# Etiquette

Open source maintainers are tired of AI slop: one 2026 catalog counts 23 of
220 projects banning AI contributions outright and 191 restricting them. The
factory earns its welcome.

- **Only opted-in repos.** The factory acts on `trustgraph/*` and
  `harlantwood/*` repos that have adopted it (a `factory.yml` workflow and a
  pinned `.claude/settings.json`). It never opens PRs or issues on third-party
  projects.
- **Only approved work.** A run starts from a maintainer's `factory:go` label,
  a schedule, or a manual dispatch; never from an outsider's comment.
- **Always disclosed.** Every PR carries the `ai-generated` label, a header
  naming the factory version, model and run URL, and `Assisted-by:` /
  `Factory-Run:` commit trailers.
- **Drafts first.** PRs open as drafts and leave draft only when every gate
  passes and the reviewer agent has had its say.
- **Small and few.** One issue per PR. At most 3 open factory PRs per repo.
- **Explain, don't argue.** If a reviewer pushes back, the factory changes the
  code or closes the PR; it does not debate.
- **Upstream politely.** Contributions to other projects (e.g. an
  `eddsa-jcs-2022` suite for spruceid/ssi) are written up by the factory but
  opened by a human, under that project's contribution policy.
