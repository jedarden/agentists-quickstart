# agentists-quickstart

Turns a bare Debian/Ubuntu VPS into a working Claude Code/Codex + [herdr](https://herdr.dev)
coding environment. One setup script and one command (`start`), nothing else required.

## Quick start

On a fresh **headless server** (not your laptop/desktop — see below):

```bash
curl -fsSL https://raw.githubusercontent.com/jedarden/agentists-quickstart/main/bootstrap.sh | bash
```

The very first time, run `source ~/.profile` (or just reconnect over SSH) once — `~/.local/bin`
didn't exist yet when this shell logged in, so it isn't on `PATH` until the next login.
`bootstrap.sh` will tell you if this applies. After that, any time you want to start or
rejoin a session, from any shell:

```bash
start claude
start codex
```

The selected agent also becomes the default for new Herdr panes. Run `start` with no
agent in a terminal and it prompts instead. `start --agent claude` and the `--claude` /
`--codex` shortcuts are equivalent to naming the agent.

**Upgrading from an earlier install** (where this was `start.sh`): re-run `bootstrap.sh`.
It installs `start`, repoints the `~/.bashrc` hook at it, and leaves `start.sh` as a
symlink to `start` so nothing that still calls the old name breaks.

## What each piece does

- **`bootstrap.sh`** — one-time setup. Installs Claude Code, Codex, and herdr, wires up
  both Herdr agent integrations, and installs the `start` command + a passwordless-sudo
  rule it needs for OOM protection. Safe to re-run — every step is idempotent.
- **`start`** — the command that selects an agent and launches a session. Run from a
  plain terminal, it launches/attaches Herdr and the selected agent runs inside it
  automatically.

## Not for your personal computer

`bootstrap.sh` runs the agents with their approval and sandbox checks bypassed. That's
fine on a dedicated VPS; it's not something you want on a machine with your own files,
browser sessions, or SSH keys on it. `bootstrap.sh` checks for signs it's running on a
laptop/desktop (chassis type, battery, an active display) and asks for explicit
confirmation before proceeding if so.

## Prerequisites

- A Debian or Ubuntu VPS (apt-based — other distros aren't supported yet)
- A user with sudo access

---

Part of [jedarden.com](https://jedarden.com) · Read the write-up: [jedarden.com/guides/workflow/](https://jedarden.com/guides/workflow/)

*This GitHub repo is a read-only mirror of git.ardenone.com/jedarden/agentists-quickstart — issues and PRs are welcome here either way.*
