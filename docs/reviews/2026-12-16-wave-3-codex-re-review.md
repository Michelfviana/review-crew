# Wave 3 re-review (Codex, read-only)

Reviewer: Codex via Orca (dispatch `ctx_de74addb28c1`), follow-up of the original wave 3 review. Checked `main` at `4d9e8ab` against `f517155`: 208 specs, RuboCop, Brakeman, security gate (3/3 scanners). Saved verbatim below.

I re-reviewed main at 4d9e8ab against f517155 in a detached checkout, ran all 208 specs with _review, ran RuboCop and Brakeman, and ran the security gate with all three scanners passing and its generic project check skipped.

Original findings
| Finding | Status | Evidence |
| --- | --- | --- |
| Paid access and spend | Partly fixed | app/services/paid_usage_policy.rb:15–35 serializes entitlement and UTC allocation checks, but app/services/agents/tool_loop.rb:38–65 and app/services/llm/adapters/ollama.rb:9 still permit overspend |
| Reset path leaked token | Fixed in Rails | config/routes.rb:5–6, app/controllers/passwords_controller.rb:18–24 and config/initializers/filter_parameter_logging.rb:6–14 move the token to a filtered GET query and POST body; proxy query logging remains deployment-dependent |
| Fan-in counted scheduled retry as terminal | Fixed | app/services/agents/base.rb:23–25 and app/jobs/specialist_job.rb:7–10 keep retries queued until exhaustion |
| Lost enqueue stranded run | Partly fixed | app/services/review_runs/recovery.rb:19–41 and config/recurring.yml:12–21 add a periodic production repair; the handoff remains non-atomic and bin/dev does not start a Solid Queue scheduler |
| Duplicate jobs could overwrite output | Partly fixed | app/models/agent_step.rb:22–30 prevents simultaneous claims in normal delivery; app/services/review_runs/recovery.rb:23–28 can revoke a claim without fencing its old worker |
| Diff and provider bodies logged | Fixed | config/initializers/filter_parameter_logging.rb:6–8 and app/services/llm/adapters/http_adapter.rb:36–44 filter diff parameters and suppress provider bodies |
| Production mail host and transport | Partly fixed | config/environments/production.rb:56–67 supplies HTTPS and STARTTLS; app/mailers/application_mailer.rb:2 still uses a placeholder sender |
| Role tool allowlist | Fixed | app/services/agents/tool_loop.rb:84–98 validates the role and arguments before tool execution |
| Malformed replies could escape typed errors or silently discard findings | Fixed for the reported shapes | app/services/llm/adapters/anthropic.rb:48–73 and app/services/llm/adapters/ollama.rb:44–58 type-check responses; app/services/agents/tools.rb:67–76 and tool_loop.rb:22–30 require reviewer IDs |
| Large diffs and finding counts | Partly fixed | app/models/review_run.rb:83–86 and app/services/agents/specialist.rb:29–37 cap bytes and rows, but app/views/review_runs/_diff.html.erb:5 still builds one DOM node per line and specialist.rb:30 builds and validates all candidates before taking 50 |
| Quoted Git paths | Fixed for the reproduced case | app/services/unified_diff.rb:54–70,82–97 resolves quoted UTF-8 paths from headers and has targeted specs |
| Standalone Docker had no worker | Fixed by configuration | Dockerfile:75–80 and config/puma.rb:38 enable Solid Queue; a live container deployment was outside this check |
| Blank password could report reset success | Fixed | app/controllers/passwords_controller.rb:42–55 requires both fields and a changed digest |
| Open cable socket survived revocation | Fixed in the normal path | app/channels/application_cable/connection.rb:3–7 and app/models/session.rb:4–8 identify and disconnect by session after commit |
| Leaked signed stream name | Partly fixed | app/channels/review_run_channel.rb:5–12 verifies owner for new subscriptions, but still streams on the legacy run-only name |
| Model follows untrusted text | Partly fixed | app/services/agents/tool_loop.rb:84–98 limits tool authority; app/services/agents/prompts.rb:4–8,56–66 still depends on the model for verdict integrity |

New or residual findings confirmed by trace unless marked reproduced
- High — app/services/agents/tool_loop.rb:38–65 and app/services/llm/adapters/ollama.rb:5–9,21–23 — Parallel calls reserve 4,096 output tokens while Ollama permits 12,288 by default, and input uses a three-bytes-per-token estimate; a call can settle above its reservation and exceed the run budget and the allocation backing paid admission; have the adapter supply the actual generation ceiling including thinking and a provider-aware input bound, then enforce the output allowance on the wire
- Medium — app/services/agents/tool_loop.rb:44–54 — Timeout after provider acceptance or a billed but malformed success frees the entire hold, so retries can spend unaccounted tokens; settle usage when available and retain the hold for an ambiguous accepted request until reconciliation
- Medium — app/services/review_runs/recovery.rb:23–28,48–57 and app/models/agent_step.rb:38–41 — Recovery treats elapsed timestamps as ownership; if a stalled attempt later returns after a reclaim, it can subtract an already cleared reservation and still write findings or state, and a queued run older than an hour can be failed amid a healthy backlog; distinguish queued work from expired running leases and require an attempt generation on settlement, result writes, and completion
- Medium — app/channels/review_run_channel.rb:12, app/models/review_run.rb:22 — Previously issued run-only signatures still address the live broadcast stream through the default Turbo channel, which verifies the signature without checking run ownership; an authenticated account holding a leaked legacy signature can still observe refresh metadata; move both broadcast and subscription to a new owner-scoped name and retire the old stream
- Medium — app/controllers/sessions_controller.rb:9–10, app/controllers/concerns/authentication.rb:41–45, app/controllers/passwords_controller.rb:43–50 — A login can verify the old password before reset acquires its lock and create a new session after the reset’s deletion commits; guard session issuance with the same user lock and recheck the authenticated digest before issuing it
- Medium — app/mailers/application_mailer.rb:2 and config/environments/production.rb:56–67 — Reproduced that the production reset message uses from@example.com even with APP_HOST configured; a relay requiring a verified sender may reject it; require a configurable verified sender and cover From in the production mail spec

Plausible or operational
- Low — app/services/paid_usage_policy.rb:45–60 — The advisory lock and UTC day boundary are sound when server processes share configuration, but past Ollama runs are classified using today’s endpoint and a loopback proxy can route to billed inference; persist the billing classification per admission and make exemption an explicit operator setting reserved for trusted local inference
- Low — config/routes.rb:5 and config/initializers/filter_parameter_logging.rb:6–14 — A reverse proxy that logs full query strings can retain a fresh token even though Rails filters it; document and verify logging redaction at the ingress
- Medium — app/services/agents/prompts.rb:4–8,56–66 — Model verdict manipulation remains possible in principle despite schema and tool restrictions; live-provider susceptibility was unverified, so add adversarial quality evaluations and flag suspect reviews

The detached checkout was removed and no tracked files changed, with the budget ceiling, claim fencing, legacy stream retirement, reset-login race, and deployment mail checks still open.
