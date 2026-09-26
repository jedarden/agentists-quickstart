#!/usr/bin/env bash
# bootstrap.sh — one-time setup: turns a bare Debian/Ubuntu VPS into a
# Claude Code/Codex + herdr coding environment. Safe to re-run (idempotent).
#
#   curl -fsSL https://raw.githubusercontent.com/jedarden/agentists-quickstart/main/bootstrap.sh | bash
#
set -euo pipefail

START_URL="https://raw.githubusercontent.com/jedarden/agentists-quickstart/main/start"
BIN_DIR="$HOME/.local/bin"
# Captured before this script exports BIN_DIR onto its own PATH below — used
# at the end to tell whether the *parent* (invoking) shell can already find
# `start`, since this script's own PATH changes don't propagate back to it.
INHERITED_PATH="$PATH"
FORCE="${BOOTSTRAP_FORCE:-0}"
[[ "${1:-}" == "--force" ]] && FORCE=1

log() { echo "[bootstrap] $*"; }
err() { echo "[bootstrap] ERROR: $*" >&2; exit 1; }

# --- Refuse to run on what looks like a personal computer, without consent ---
# This installs `claude --dangerously-skip-permissions` sessions by default —
# fine on a dedicated VPS, not something you want on a machine with your own
# files, browser sessions, or SSH keys on it.
looks_personal() {
    if command -v hostnamectl &>/dev/null; then
        case "$(hostnamectl chassis 2>/dev/null)" in
            desktop | laptop | convertible | tablet) return 0 ;;
        esac
    fi
    compgen -G "/sys/class/power_supply/BAT*" &>/dev/null && return 0
    [[ -n "${DISPLAY:-}" || -n "${WAYLAND_DISPLAY:-}" ]] && return 0
    return 1
}

if looks_personal && [[ "$FORCE" != "1" ]]; then
    echo "This looks like a personal computer (laptop/desktop with a display), not a headless server."
    echo "Re-run with --force (or BOOTSTRAP_FORCE=1) if you're sure you want this here."
    if [[ -r /dev/tty ]]; then
        read -r -p "Type 'yes' to continue anyway: " confirm </dev/tty
        [[ "$confirm" == "yes" ]] || err "aborted."
    else
        err "no controlling terminal to confirm on — refusing to proceed non-interactively."
    fi
fi

# --- Package manager check ---
command -v apt-get &>/dev/null || err "apt-get not found — only Debian/Ubuntu are supported."

# --- Baseline packages ---
log "installing baseline packages..."
sudo apt-get update -qq
sudo apt-get install -y -qq git curl ca-certificates nodejs npm

# --- Claude Code CLI ---
get_installed_claude_version() {
    command -v claude &>/dev/null && claude --version 2>&1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1
}
get_latest_claude_version() {
    curl -fsSL "https://storage.googleapis.com/claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases/latest" 2>/dev/null \
        | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1
}
version_lt() {
    [[ "$1" == "$2" ]] && return 1
    [[ "$(printf '%s\n%s' "$1" "$2" | sort -V | head -n1)" == "$1" ]]
}

export PATH="$BIN_DIR:$PATH"
installed="$(get_installed_claude_version || true)"
latest="$(get_latest_claude_version || true)"
if [[ -z "$installed" ]]; then
    log "installing Claude Code..."
    curl -fsSL https://claude.ai/install.sh | bash
    export PATH="$BIN_DIR:$PATH"
    command -v claude &>/dev/null || err "Claude Code install failed."
    log "Claude Code installed: $(get_installed_claude_version)"
elif [[ -n "$latest" ]] && version_lt "$installed" "$latest"; then
    log "updating Claude Code $installed -> $latest..."
    curl -fsSL https://claude.ai/install.sh | bash
else
    log "Claude Code up to date ($installed)."
fi

# --- Codex CLI ---
log "installing/updating Codex CLI..."
npm install -g --prefix "$HOME/.local" @openai/codex@latest
command -v codex &>/dev/null || err "Codex CLI install failed."
log "Codex CLI ready ($(codex --version 2>&1))."

# --- herdr ---
if ! command -v herdr &>/dev/null; then
    log "installing herdr..."
    curl -fsSL https://herdr.dev/install.sh | sh
    [[ -x "$BIN_DIR/herdr" ]] && export PATH="$BIN_DIR:$PATH"
    command -v herdr &>/dev/null || err "herdr install failed."
    log "herdr installed: $(herdr --version 2>&1)"
else
    log "herdr already installed ($(herdr --version 2>&1))."
fi

log "wiring herdr's Claude Code integration..."
herdr integration install claude \
    || log "warning: 'herdr integration install claude' failed — start still works, session-identity persistence won't."
log "wiring herdr's Codex integration..."
herdr integration install codex \
    || log "warning: 'herdr integration install codex' failed — start still works, session-identity persistence won't."

# --- Passwordless sudo for OOM protection (start uses this to protect
#     the herdr server process — losing it takes every pane down at once) ---
log "granting passwordless 'choom' so start can protect the herdr server from the OOM killer..."
SUDOERS_FILE="/etc/sudoers.d/herdr-oom-protect"
CHOOM_PATH="$(command -v choom || echo /usr/bin/choom)"
echo "$(id -un) ALL=(root) NOPASSWD: ${CHOOM_PATH} -n -1000 -p *" | sudo tee "$SUDOERS_FILE" >/dev/null
sudo chmod 440 "$SUDOERS_FILE"
sudo visudo -cf "$SUDOERS_FILE" >/dev/null || err "generated sudoers rule failed validation — check $SUDOERS_FILE"

# --- Install `start` to a stable, on-PATH location ---
# Use the sibling `start` only when this script is a real file (a checkout).
# Piped from curl, BASH_SOURCE[0] is empty and dirname gives ".", which would
# pick up whatever file called `start` happens to sit in the current directory.
SRC_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
    SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
mkdir -p "$BIN_DIR"
if [[ -n "$SRC_DIR" && -f "$SRC_DIR/start" ]]; then
    [[ "$SRC_DIR/start" -ef "$BIN_DIR/start" ]] || cp "$SRC_DIR/start" "$BIN_DIR/start"
else
    curl -fsSL "$START_URL" -o "$BIN_DIR/start"
fi
chmod +x "$BIN_DIR/start"

# --- Migrate an earlier install that used ~/.local/bin/start.sh ---
# Keep `start.sh` working as a symlink to `start`. The ~/.bashrc hook below is
# rewritten, but if that can't happen (a customised bashrc), every new herdr
# pane would otherwise try to exec a missing file and close immediately.
if [[ -f "$BIN_DIR/start.sh" || -L "$BIN_DIR/start.sh" ]] \
    && [[ "$(readlink "$BIN_DIR/start.sh" 2>/dev/null || true)" != "start" ]]; then
    log "migrating $BIN_DIR/start.sh -> start (start.sh is now a symlink to it)..."
    ln -sfn start "$BIN_DIR/start.sh"
fi

# --- Auto-launch the selected agent in every pane herdr creates ---
# herdr sets HERDR_ENV (+ HERDR_PANE_ID/HERDR_TAB_ID/HERDR_WORKSPACE_ID) in
# every pane it spawns. This hook makes each new pane immediately hand off to
# `start`, which reads the selection made before herdr launched and execs the
# selected agent directly.
BASHRC="$HOME/.bashrc"
OLD_BASHRC_HOOK='[[ -n "$HERDR_ENV" ]] && [[ $- == *i* ]] && exec "$HOME/.local/bin/start.sh"'
BASHRC_HOOK='[[ -n "$HERDR_ENV" ]] && [[ $- == *i* ]] && exec "$HOME/.local/bin/start"'
if grep -qxF "$OLD_BASHRC_HOOK" "$BASHRC" 2>/dev/null; then
    # Replace only the exact line an earlier run wrote. Writing through cat
    # keeps ~/.bashrc's permissions and any symlink (dotfile managers).
    log "pointing the herdr auto-launch hook in ~/.bashrc at 'start'..."
    tmp_bashrc="$(mktemp)"
    awk -v old="$OLD_BASHRC_HOOK" -v new="$BASHRC_HOOK" '$0 == old { print new; next } { print }' "$BASHRC" >"$tmp_bashrc"
    cat "$tmp_bashrc" >"$BASHRC"
    rm -f "$tmp_bashrc"
fi
if ! grep -qF "$BASHRC_HOOK" "$BASHRC" 2>/dev/null; then
    log "adding herdr auto-launch hook to ~/.bashrc..."
    {
        echo ""
        echo "# agentists-quickstart: auto-launch selected agent in herdr-spawned panes"
        echo "$BASHRC_HOOK"
    } >>"$BASHRC"
fi

log "done."
case ":$INHERITED_PATH:" in
*":$BIN_DIR:"*)
    log "Run 'start claude' or 'start codex' to launch a session."
    ;;
*)
    # First-ever run: ~/.local/bin didn't exist yet when this shell logged in,
    # so ~/.profile's PATH check skipped it. It'll be picked up on next login;
    # for right now, either of these works:
    log "'$BIN_DIR' isn't on PATH in this shell yet. Run 'source ~/.profile' (or reconnect), then 'start claude' / 'start codex' works normally."
    ;;
esac
