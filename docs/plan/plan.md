# agentists-quickstart — plan

## Architecture

A setup script and a launcher command, no other moving parts:

- `bootstrap.sh` — one-time, idempotent VPS provisioning (Claude Code, Codex, herdr,
  both agent integrations, the `start` command, a `~/.bashrc` auto-launch hook, and an
  OOM-protection sudoers rule).
- `start` — the agent selector and session entry point, installed at `~/.local/bin/start`
  and run as `start claude` / `start codex`. It records the interactive, positional or
  flag-selected agent, then branches on `$HERDR_ENV`: set → exec that agent directly;
  unset → exec `herdr`, which re-invokes `start` in the new pane via the hook.

No server component, no data model. Debian/Ubuntu (apt) only.

## Predecessor

This repo replaces `agentists-quickstart-deprecated` (renamed, not deleted — history
intact there), which was a DevPod/devcontainer template with branch-per-workspace
configs. That approach was retired in favor of matching how the reference host actually
runs: bare VPS + herdr, no containers.

## Implementation phases

- [x] Phase 1: `bootstrap.sh` — personal-machine guard, package installs, herdr +
      Claude Code/Codex, sudoers rule, `.bashrc` hook.
- [x] Phase 2: `start.sh` — agent selection, `HERDR_ENV` branch, OOM protection, herdr
      launch.
- [x] Phase 3: README + CLAUDE.md (agent-facing operating notes).
- [ ] Phase 4: Validate end-to-end on an actual fresh VPS (has only been reviewed, not
      run against a real fresh box yet).
- [x] Phase 5: `start.sh` → `start` command (`start claude` / `start codex`). Decided:
      the repo file is `start`, installed as `~/.local/bin/start`; `bootstrap.sh` migrates
      earlier installs by rewriting the exact old `~/.bashrc` hook line and leaving
      `start.sh` as a symlink to `start` (a pane that execs a missing file closes
      immediately, so the shim covers a hook that couldn't be rewritten). The raw URL
      `.../main/start.sh` no longer exists; `bootstrap.sh` fetches `.../main/start`.

## Open questions

- No fleet/multi-agent-naming support (such as NATO names). The launcher supports a
  single persisted Claude/Codex choice used by newly created panes.
- Other distros (non-apt) are unsupported; add if/when actually needed.
