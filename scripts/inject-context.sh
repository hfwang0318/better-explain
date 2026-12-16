#!/usr/bin/env bash
# Emit the always-on Better Explain contract as UserPromptSubmit additionalContext.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONTEXT_FILE="$SCRIPT_DIR/../hooks/user-prompt-submit.md"

if [[ ! -f "$CONTEXT_FILE" ]]; then
  echo "better-explain: context file not found: $CONTEXT_FILE" >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "better-explain: python3 is required to emit hook JSON. Install python3 or remove this hook from ~/.claude/settings.json." >&2
  exit 1
fi

python3 - "$CONTEXT_FILE" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as f:
    text = f.read().strip()

print(json.dumps({
    "hookSpecificOutput": {
        "hookEventName": "UserPromptSubmit",
        "additionalContext": text,
    }
}, ensure_ascii=False))
PY
