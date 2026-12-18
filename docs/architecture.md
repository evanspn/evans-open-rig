# Architecture

## workshop (the development rig)
| Pod | Seat | Agent | Runtime |
|---|---|---|---|
| orchestration | orchestrator | shipped `orchestration/orchestrator` | claude-code |
| implementation | builder | shipped `development/implementer` | claude-code |
| implementation | builder-2 | shipped `development/implementer` | claude-code (sonnet 5.5) |
| implementation | qa | local `agents/qa` | claude-code |
| implementation | overflow (optional, not in `rig.yaml`) | local `agents/overflow` | pi (OpenRouter, pay-per-token) |
| delivery | pr-watcher | local `agents/pr-watcher` | claude-code (haiku 4.5) |
| security | reviewer | local `agents/security-reviewer` | claude-code (opus 5.5) |
| security | pen-tester | local `agents/pen-tester` | claude-code (opus 5.5) |

| Seat | Rig policy (recorded) | Claude Code rules (enforced by the harness) |
|---|---|---|
| orchestrator, builder, builder-2 | `builtin:standard` | project `.claude/settings.json` from `scripts/apply-deny-rules.sh` (they ship with OpenRig) |
| qa | `builtin:standard` | role `dev`: deny list, rig verbs and read-only git allowed, edits inside the project |
| pr-watcher | `builtin:locked` | role `watch`: read PRs and CI; merging asks (standard) or is allowed (permissive); no edits, no pushes, no `gh api` |
| security reviewer | `builtin:locked` | role `review`: read-only, no commits, pushes or merges |
| pen tester | `builtin:locked` | role `review`: read-only; every active probe asks; tests only what its row puts in scope |
| overflow (optional) | n/a | **none**: Pi runtime, no approval prompts, no Claude Code rules; see [pi-overflow.md](pi-overflow.md) |
| oversight monitor | `builtin:locked` | role `monitor`: read rig state and send messages only, no edits, no `gh` |

Work flows orchestrator -> builder (or builder-2) -> QA -> pr-watcher; the pr-watcher routes failures back to the builder. The security reviewer is consulted by the orchestrator or builder on trust-boundary changes, and the pen tester by the orchestrator on request against a scoped target; neither is a gate on routine work. The overflow seat takes small, self-contained rows only when a plan-limited seat is blocked (rules in `rigs/workshop/CULTURE.md`).
Handoffs are durable queue rows, not chat (see `rigs/workshop/CULTURE.md`).

## oversight (standing monitor)
One cheap-model seat (`monitor`) that watches other rigs for loops, drift and token burn, nudges the owning
orchestrator, and escalates to the human. One oversight rig serves all project rigs. On its first start the monitor
registers a 30-minute heartbeat for itself from `rigs/oversight/heartbeat.yaml` (`rig watchdog register`, which asks you once).

`scripts/stand-down.sh [rig]` snapshots a rig and tears it down, refusing while queue rows are still pending, in progress or
blocked; it prints the restore command.

## Not included
The always-on `kernel` rig ships with OpenRig. Project-specific rigs and ad-hoc seats (e.g. a design seat) are intentionally left out. The agent-file rules in `rigs/workshop/agents/AUTHORING.md` explain how to add one.
