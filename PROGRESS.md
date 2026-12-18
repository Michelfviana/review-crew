# Progress

## Goal

Portfolio project: prove that one engineer ships a well-built Rails 8 system
fast by orchestrating AI agents. The app: AI agents review a code diff
(planner → parallel specialists → reviewer), live in the browser.

## Status (2026-12-16 22:18)

- Waves 0–4 done, all on local `main` (not pushed). `bin/ci` green: 211 specs,
  98% line coverage, about 20 s. Security gate: gitleaks, OSV-Scanner and
  Semgrep pass.
- Wave 3: Codex review (2 high / 12 medium / 3 low) → 3 parallel fix workers
  (F1 Claude, F2 Codex, F3 Codex) → Codex re-review (8 fixed, 8 partly, 1 new
  high from a lead fix) → short solo round fixed the high and 3 mediums.
  Both reviews verbatim in `docs/reviews/`.
- Real local-model run (Ollama `ornith-1.5:9b`) completed end to end after the
  thinking-headroom fix: 4 min 14 s, 15 findings → 10. Screenshot in
  `docs/screenshots/report-ollama.png`.
- README has screenshots, highlights, "How it was built" and the known
  limitations left open on purpose.

## After the clock (2026-12-17 and 18)

- Fixed the log filter that returned 500 on every page; dark mode, interface
  polish and the Portuguese guide. `bin/ci` green: 217 specs.
- README leads with the idea, the motivation and dark screenshots of a new
  real Ollama run (8 min 13 s, 19 findings to 9).
- Engineer approved a public GitHub repository and chose not to host the app.

## Next

1. Optional: the open items in README "Known limitations"; Anthropic run once
   a key is configured (`users:grant_paid[email]` is needed for paid providers).

## Notes

- Dev DB: `docker compose up -d --wait` (user must be in the `docker` group).
- Ruby gems live in the user gem home; see `AGENTS.md` for the env exports.
- Dev servers may be running on ports 3100 (fake) and 3101 (Ollama); demo
  login `demo@example.com` / `demo-password-123` (dev DB only).
- Orca worker worktrees live in `~/orca/workspaces/review-crew/`; their branches
  are merged and can be removed.
