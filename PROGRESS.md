# Progress

## Goal

Portfolio project: prove that one engineer ships a well-built Rails 8 system
fast by orchestrating AI agents. The app: AI agents review a code diff
(planner → parallel specialists → reviewer), live in the browser.

## Status (2026-12-16 21:56)

- Waves 0–2 done: domain, LLM layer (fake, Anthropic, Ollama), agents,
  orchestration jobs, live UI, CI. `bin/ci` green (117 specs, ~95% coverage).
- Verified in the running dev app: fake run in 0.3 s; real run on local Ollama
  (`ornith-1.5:9b`) produced genuine findings, including an access-control
  regression the heuristics miss.
- Wave 3 in progress: cross-model review by Codex found 2 high / 12 medium /
  3 low (`docs/reviews/`). Fix workers F1 (Claude, flow), F2 (Codex, auth),
  F3 (Codex, adapters/deploy) running in Orca run `run_1d130878e8f7`.

## Next

1. Review and merge F1–F3; regenerate `db/schema.rb` if both F1 and F2 add migrations.
2. Codex re-review of the fixes; `orchestration-gate --security`; `bin/ci`.
3. Wave 4: README with real screenshots (`docs/screenshots/`) and final numbers
   from `docs/build-log.md`; push to GitHub only after the engineer reviews.

## Notes

- Dev DB: `docker compose up -d --wait` (user must be in the `docker` group).
- Ruby gems live in the user gem home; see `AGENTS.md` for the env exports.
- Dev servers may be running on ports 3100 (fake) and 3101 (Ollama).
