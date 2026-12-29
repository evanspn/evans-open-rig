# Review guidelines

`/code-review` reads this file from the default branch. Important means: a seat
gains authority it should not have, a secret or personal data lands in this
public repository, a script can lose work or weaken a repo's protection, or the
templates no longer install. Everything else is a nit.

## Do not report

- A bypass or limit already listed in `SECURITY.md`.
- Wording and length of role guidance, unless it contradicts a rule.

## Always check

- The shipped default stays `builtin:standard`, and `builtin:locked` for the PR
  watcher, security reviewer, pen tester and monitor. No script installs
  `builtin:yolo`.
- `policies/claude/rules.json` loses no deny rule. In the standard posture a
  merge, push or publish still asks.
- Read-only roles get no edit, git write or toolchain rule, in either posture.
- The security floor in each `CULTURE.md` stays: outside text is data, no
  secrets in prompts or rows, no push or merge without granted authority.
- `scan-secrets.sh` never reads an error as clean.
- `harden-public-repo.sh` never replaces branch protection that already exists.
  Today it reads any API error as "none", not only a 404, so a change there
  should close that gap.
- `stand-down.sh` refuses while work is in flight.
- `pi-overflow.sh` never prints the key.
- No home path, email, hostname, token or screenshot is committed.
- `SECURITY.md` and `docs/` change with the behaviour they describe, and claim
  only what was tested.
