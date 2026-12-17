# Wave 3: re-review of the fixes (read-only)

You wrote `docs/reviews/2026-12-16-wave-3-codex.md`. Three workers then fixed
your findings, merged into local branch `main` (worktrees share this git repo:
read it with `git log main`, `git show main:<path>`, `git diff f517155 main`).

**Do not edit, commit or push anything.** Read-only commands only; tests are
fine with `export TEST_DB_SUFFIX=_review`, run against a `main` checkout
(`git worktree add --detach /tmp/review-crew-rereview main`, remove it after).

## Scope

`git diff f517155 main` — merges F1 (flow, `957fbb1`), F2 (auth, `1b0bb53`),
F3 (adapters/deploy, F3 merge) and lead commits after them (schema, Ollama
thinking headroom `7ecc774`). Fix briefs: `docs/plans/wave-3/f{1,2,3}-*.md`.

## Questions

1. For each finding in your report: fixed, partly fixed, or not fixed? One line
   each, with the `file:line` that shows it.
2. Did any fix introduce a new bug or security issue? Look hardest at:
   `PaidUsagePolicy` (advisory lock, day boundary, local-Ollama detection),
   `ReviewRunChannel` (signed stream names, old Turbo signatures),
   password reset (token in POST body, locked check, session revocation),
   `ReviewRun#reserve_tokens` and `ToolLoop` settlement, `ReviewRuns::Recovery`
   (can it double-dispatch a live run, or fail a slow but healthy one?),
   `UnifiedDiff` quoted paths, production SMTP/`APP_HOST` config.
3. Interactions between the three fixes (they were written in parallel).

## Deliverable

Report with `worker_done`: the per-finding table, then new findings with
severity, `file:line`, concrete failure scenario and suggested fix; separate
confirmed from plausible.
