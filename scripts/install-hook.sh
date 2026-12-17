#!/usr/bin/env bash
# Install/uninstall the better-explain skill link and hooks in Claude Code settings.
# Installs:
#   - UserPromptSubmit hook: concise always-on contract each turn (inject-context.sh)
#   - SessionStart hook (startup|resume|clear|compact): full always-on ruleset injection
#     when the opt-in flag file `.better-explain-always` exists (always-on.sh)
# Set CLAUDE_HOME / CLAUDE_CONFIG_DIR to override ~/.claude (useful for testing).
# Usage: ./scripts/install-hook.sh [--uninstall]
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILL_ROOT="$SKILL_DIR/skills/better-explain"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-${CLAUDE_HOME:-$HOME/.claude}}"
SKILLS_DIR="$CLAUDE_DIR/skills"
TARGET="$SKILLS_DIR/better-explain"
SETTINGS="$CLAUDE_DIR/settings.json"
INJECT="$SKILL_DIR/scripts/inject-context.sh"
ALWAYS="$SKILL_DIR/scripts/always-on.sh"
COMMAND="bash \"$INJECT\""
MODE="${1:-install}"

if ! command -v python3 >/dev/null 2>&1; then
  echo "better-explain: python3 is required to update $SETTINGS. Install python3 and re-run." >&2
  exit 1
fi

if [[ "$MODE" == "--uninstall" ]]; then
  if [[ -L "$TARGET" ]]; then
    rm "$TARGET"
    echo "removed skill link: $TARGET"
  fi
  if [[ -f "$SETTINGS" ]]; then
    python3 - "$SETTINGS" <<'PY'
import json
import shutil
import sys
import time

settings_path = sys.argv[1]
with open(settings_path, encoding="utf-8") as f:
    data = json.load(f)

hooks_root = data.get("hooks", {})
removed = 0
for event in list(hooks_root.keys()):
    groups = hooks_root.get(event, [])
    new_groups = []
    for group in groups:
        hooks = [
            hook for hook in group.get("hooks", [])
            if not (
                "better-explain" in hook.get("command", "")
                and ("inject-context.sh" in hook.get("command", "") or "always-on.sh" in hook.get("command", ""))
            )
        ]
        removed += len(group.get("hooks", [])) - len(hooks)
        if hooks:
            group["hooks"] = hooks
            new_groups.append(group)
    if new_groups:
        hooks_root[event] = new_groups
    else:
        hooks_root.pop(event, None)
if "hooks" in data and not hooks_root:
    data.pop("hooks", None)

if removed:
    backup = f"{settings_path}.bak-better-explain-{time.strftime('%Y%m%d%H%M%S')}"
    shutil.copy2(settings_path, backup)
    with open(settings_path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")
    print(f"backup: {backup}")
    print(f"removed {removed} hook(s) from {settings_path}")
else:
    print(f"no better-explain hook found in {settings_path}")
PY
  fi
  echo "done. Restart Claude Code to apply."
  exit 0
fi

mkdir -p "$SKILLS_DIR"

if [[ -L "$TARGET" || ! -e "$TARGET" ]]; then
  ln -sfn "$SKILL_ROOT" "$TARGET"
  echo "linked skill: $TARGET -> $SKILL_ROOT"
else
  echo "existing directory at $TARGET is not a symlink; leaving it untouched." >&2
  echo "Remove it or copy this skill there manually, then re-run." >&2
  exit 1
fi

chmod +x "$SKILL_DIR/scripts/inject-context.sh" "$SKILL_DIR/scripts/always-on.sh"

python3 - "$SETTINGS" "$COMMAND" "$ALWAYS" <<'PY'
import json
import os
import shutil
import sys
import time

settings_path, command, always_script = sys.argv[1], sys.argv[2], sys.argv[3]

data = {}
if os.path.exists(settings_path):
    with open(settings_path, encoding="utf-8") as f:
        data = json.load(f)
    backup = f"{settings_path}.bak-better-explain-{time.strftime('%Y%m%d%H%M%S')}"
    shutil.copy2(settings_path, backup)
    print(f"backup: {backup}")

hooks = data.setdefault("hooks", {})


def upsert(event, script_name, hook_commands, matcher=None, timeout=None):
    if isinstance(hook_commands, str):
        hook_commands = [hook_commands]
    groups = hooks.setdefault(event, [])

    # Drop existing better-explain hooks for this script, then recreate the group.
    for group in groups:
        kept = [
            hook for hook in group.get("hooks", [])
            if not (
                "better-explain" in hook.get("command", "")
                and script_name in hook.get("command", "")
            )
        ]
        group["hooks"] = kept
    groups[:] = [group for group in groups if group.get("hooks")]

    entry = {
        "hooks": [
            {
                "type": "command",
                "command": hook_command,
                **({"timeout": timeout} if timeout is not None else {}),
            }
            for hook_command in hook_commands
        ]
    }
    if matcher:
        entry["matcher"] = matcher
    groups.append(entry)


upsert("UserPromptSubmit", "inject-context.sh", command)
upsert(
    "SessionStart",
    "always-on.sh",
    [f'sh "{always_script}" {part}' for part in range(1, 5)],
    matcher="startup|resume|clear|compact",
    timeout=30,
)

os.makedirs(os.path.dirname(settings_path), exist_ok=True)
with open(settings_path, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, indent=2)
    f.write("\n")

print(f"hooks configured in {settings_path}")
PY

echo "done. Restart Claude Code (or reload hooks) to activate."
