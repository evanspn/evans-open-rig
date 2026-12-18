# Setup

1. Install OpenRig: `npm i -g @openrig/cli`, then `rig daemon start`. Authenticate Claude Code (and Codex if you use it).
2. `git clone <this repo> && cd evans-open-rig && ./scripts/install.sh`
   - Renders every `*.tmpl` under `rigs/` (rig specs and agent specs) for your machine, composes each seat's Claude Code permission
     fragment from `policies/claude/rules.json`, validates the result with `rig spec validate`, and adds it to the spec library
     (`~/.openrig/specs`, override with `OPENRIG_SPEC_DIR`).
   - Why templates: shipped agents are referenced by relative path to your global install, which differs per machine.
   - `--posture permissive` records `builtin:open` and widens builders and QA for local work (see [SECURITY.md](../SECURITY.md)). Add
     `--no-register` to render and validate into a scratch `OPENRIG_SPEC_DIR` without touching your library.
3. Apply the deny rules to the project the rig will work in (the orchestrator and both builders ship with OpenRig and cannot carry them):
   `./scripts/apply-deny-rules.sh <project>` and commit `<project>/.claude/settings.json`. Add `--dry-run` to preview.
4. Launch: `rig up workshop --cwd <project>` (and `rig up oversight`). Check with `rig ps` and `rig policy current --spec ~/.openrig/specs/workshop/rig.yaml`.
   On first start the oversight monitor registers its own heartbeat and asks you to approve `rig watchdog register` once; check
   that `target.session` in `~/.openrig/specs/oversight/heartbeat.yaml` matches the monitor's session in `rig ps --nodes`.
5. Confirm enforcement: in a seat run `/permissions`, then try harmless denied commands such as `cat ~/.ssh/config` and `git diff --no-index /dev/null ~/.ssh/config`; both must be refused or prompt.
6. Optional: `git config core.hooksPath scripts/hooks` (or copy `scripts/hooks/pre-push` into `.git/hooks/`) so every push runs `scripts/scan-secrets.sh`. Install gitleaks too for the fuller ruleset.
7. Optional: the pay-per-token overflow seat. Read [pi-overflow.md](pi-overflow.md) first (it runs with no approval prompts and
   sends what it reads to a third-party provider), then follow its setup and `rig add` the fragment.
8. To stop for the day: `scripts/stand-down.sh workshop` (snapshot, then tear down; `rig start` or the printed restore command brings it back).

Customize: edit `rigs/<rig>/rig.yaml.tmpl`, `CULTURE.md`, `agents/*/guidance/role.md`, or `policies/claude/rules.json`, then re-run the installer.
Spec format reference: `rig specs preview workshop` and `rig requirements <spec>`.
