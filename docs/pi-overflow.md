# Pi overflow worker (OpenRouter), optional

A seat that runs on a pay-per-token model for when a plan-limited seat is
blocked. It uses OpenRig's Pi runtime (`runtime: pi`), which hosts
`pi --mode rpc` in the seat's pane, so queue rows, `rig send`, `rig capture`,
`rig transcript` and resume work like any other seat.

It is **not** in the default `workshop` rig. The installer renders its agent
(`rigs/workshop/agents/overflow`) and copies `fragments/overflow-member.yaml`
into your spec library; you add the seat to a running rig once the setup below
is done. Read "What this seat can do" before you do.

## Read this first: what this seat can do, and what it may see

**No approval prompts.** The Pi seat runs its tools (`bash`, `edit`, `write`,
`read`) with nothing asking you first. `--no-approve` only means Pi does not trust
project-local config files; it is not a permission policy. None of this repo's
Claude Code rules (`policies/claude/rules.json`) apply to it. The seat can run any
command as your user, in any directory it can reach. Treat it like a junior
contractor with your shell: small, well-specified rows, in directories you are
happy for it to change. Ideally run it in a container or VM.

**Data leaves your machine.** Everything the seat reads or prints (file contents,
command output, the queue row) is sent to OpenRouter and on to the model provider
behind the model id, who may log it. Rule:

- OK by default: public repos, scratch projects, code with no personal or financial data.
- Needs the operator's explicit OK in the row ("data: private OK"): any private repo.
- Never send: secrets of any kind, `~/.openrig/secrets/*`, financial or health data,
  anything with personal identifiers, any project the operator marks private, or files
  outside the task's repo.
- In OpenRouter's privacy settings turn off prompt logging/training and prefer
  zero-data-retention providers.

## One-time setup (operator)

1. **Install Pi** (user-writable, no sudo):
   ```sh
   mkdir -p ~/.openrig/pi && cd ~/.openrig/pi && npm init -y >/dev/null
   npm install @earendil-works/pi-coding-agent@1.0.4
   ln -sfn ~/.openrig/pi/node_modules/.bin/pi ~/.local/bin/pi   # ~/.local/bin must be on PATH
   pi --version
   ```
2. **Create the OpenRouter key yourself, with a hard spend limit.** In the
   OpenRouter dashboard: Keys -> Create key -> set a *credit limit* on the key
   (a small one). Do not paste the key into chat.
3. **Put it in the key file (mode 600) without it touching your shell history**:
   ```sh
   scripts/pi-overflow.sh set-key     # asks for the key with input hidden, writes mode 600
   ```
   Do not paste the key into a command line (`printf 'KEY' > file` would sit in
   your history) or into chat. If you must use the clipboard instead (macOS):
   `umask 077; pbpaste | tr -d '\r\n' > ~/.openrig/secrets/openrouter.key`, then clear the clipboard.
   Override the location with `OPENROUTER_KEY_FILE`.
4. **Check it** (refuses a key with no spend limit):
   ```sh
   scripts/pi-overflow.sh check
   ```
5. **Give the seat the key by reference** (writes a command that reads the file,
   never the key itself). The session name is `<pod>-<member>@<rig>`:
   ```sh
   scripts/pi-overflow.sh seed implementation-overflow@workshop
   ```
6. **Add the seat to the live rig**, from the installed spec directory
   (`~/.openrig/specs/workshop` by default):
   ```sh
   rig add <workshop-rig-id> implementation fragments/overflow-member.yaml --rig-root .
   ```
   `<workshop-rig-id>` is the id shown by `rig ps`.

## Day to day

- Spend: `scripts/pi-overflow.sh usage`.
- Model: one config value, `model:` in `fragments/overflow-member.yaml`
  (`openrouter/<id>`). Default `openrouter/moonshotai/kimi-k2.7-code`.
- Routing rule for the orchestrator: see "Overflow worker" in `rigs/workshop/CULTURE.md`.

## Choosing the model

Chosen from OpenRouter's public model list (`/api/v1/models`), filtered to
models that support tool calling, with these criteria: tool use, code-oriented,
at least 200K context, and a price an order of magnitude under the plan-limited
seats it stands in for. Quality was **not** benchmarked; swap the id if it
underperforms.

| Role | Model id | Context | $ per 1M in / out |
| --- | --- | --- | --- |
| Default overflow (coding) | `moonshotai/kimi-k2.7-code` | 262K | 0.67 / 3.35 |
| Cheaper, still coding-tuned | `qwen/qwen3-coder` | 262K | 0.30 / 1.00 |
| Low-stakes / mechanical | `deepseek/deepseek-v4.1-flash` | 1M | 0.04 / 0.30 |
| Higher stakes | `openai/gpt-5.6-sol` or `anthropic/claude-sonnet-5.5` | 1M | 2.00 / 10.00 |

Prices are list prices at the time of writing and move; re-check before relying on them.

## What was proved, and what was not

Proved with a scripted local stand-in model on a scratch rig (no OpenRouter):
Pi seat launch from a rig spec, startup guidance delivery, a queue row
round-trip (nudge -> claim -> edit a file -> run a test -> close with a summary),
`rig capture` and `rig transcript` output, session-file capture, kill and
restore ("resumed", same session file, a second row handled after), and
adding the seat to a running rig with `rig add`.

Not proved: any real OpenRouter call, real model quality on real tasks,
Pi's own context compaction (not triggered), and the key command resolving
against a real key (it resolves in the offline listing check only).

## Security notes

- The key is read by Pi on demand from the 0600 file via `!cat`; it is not in an
  environment variable, the rig spec, a repo, or a log. A seat that is told (or
  tricked) to `cat` the file can still read it, because it runs as you. The
  OpenRouter spend limit is what bounds the damage.
- `AGENTS.md` is written into the seat's `cwd` by OpenRig (guidance merge).
  Give the overflow seat a working directory where that is acceptable.
- Pi runs with `--no-approve` (project-local files are not trusted) unless the
  rig launch posture says otherwise.
