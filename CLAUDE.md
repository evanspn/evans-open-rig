# evans-open-rig: agent notes

OpenRig templates: rigs, agent roles, permission rules and the scripts that install
them. See `README.md`, and `SECURITY.md` before touching `policies/` or `scripts/`.
This repository is public.

## Reviews and merges

- `/code-review` reads `REVIEW.md` from the default branch. Update it in the PR
  that changes a rule or fixes a bug it should have caught.
- Merge once `/code-review` finds nothing important. There is no CI, so first run
  `scripts/scan-secrets.sh`, `bash -n` on the changed scripts, `python3 -m json.tool`
  on `policies/claude/rules.json`, and, where the OpenRig CLI is installed,
  `OPENRIG_SPEC_DIR=$(mktemp -d) scripts/install.sh --no-register`.
- Nothing deploys, and rigs already running don't change. After a merge, check that
  `main` holds the change and passes the same checks. If it doesn't, revert first,
  then fix. A leaked secret needs rotating, not only a revert.
