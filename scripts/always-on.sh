#!/usr/bin/env sh
# SessionStart hook: when the user opts in by creating $CLAUDE_CONFIG_DIR/.better-explain-always
# (default ~/.claude/.better-explain-always), inject the complete always-on ruleset
# (skills/better-explain/SKILL.md) as multiple parts.
#
# Claude Code truncates each hook's additionalContext at 8000 UTF-16 code units / 200 lines.
# The full SKILL.md exceeds that single-hook limit, so hooks.json registers this script
# several times with a part number; each invocation emits one part under the limit and
# Claude Code combines all parts into the session context. The hook is registered with
# matcher "startup|resume|clear|compact", so the full ruleset is re-injected after compaction.
# Never block session start: any failure exits 0 silently.

claude_dir="${CLAUDE_CONFIG_DIR:-${CLAUDE_HOME:-$HOME/.claude}}"
flag_path="$claude_dir/.better-explain-always"
part="${1:-1}"

# Only fire when the user has opted in.
[ -f "$flag_path" ] || exit 0

case "$part" in
  ''|*[!0-9]*) exit 0 ;;
esac

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
skill_dir=$(CDPATH= cd -- "$script_dir/../skills/better-explain" && pwd) || exit 0
skill_path="$skill_dir/SKILL.md"
[ -f "$skill_path" ] || exit 0

command -v python3 >/dev/null 2>&1 || exit 0

python3 - "$skill_path" "$part" "$flag_path" "$skill_dir" <<'PY'
import sys
import time
from pathlib import Path

skill_path, part_arg, flag_path, skill_dir = sys.argv[1:5]
try:
    part = int(part_arg)
except ValueError:
    sys.exit(0)
if part < 1:
    sys.exit(0)

lines = Path(skill_path).read_text(encoding="utf-8").splitlines()

# Strip YAML frontmatter (name/description metadata), keeping the full body.
if lines and lines[0].strip() == "---":
    for i in range(1, len(lines)):
        if lines[i].strip() == "---":
            lines = lines[i + 1:]
            break

while lines and not lines[0].strip():
    lines.pop(0)
if not lines:
    sys.exit(0)

# Split at level-2 headings so parts never cut through a section.
sections = []
current = []
for line in lines:
    if line.startswith("## ") and current:
        sections.append(current)
        current = [line]
    else:
        current.append(line)
if current:
    sections.append(current)


def code_units(text):
    # Match JavaScript string length / Claude Code's maxCodeUnits (UTF-16 code units).
    return len(text.encode("utf-16-le")) // 2


# Leave comfortable margin below the 8000-unit / 200-line per-hook limit.
MAX_UNITS = 6000
MAX_LINES = 180

parts = []
current = []
current_units = 0
current_lines = 0
for section in sections:
    section_text = "\n".join(section) + "\n"
    section_units = code_units(section_text)
    section_lines = len(section)

    # Pack whole sections together when they fit; otherwise start a new part.
    if current and (current_units + section_units > MAX_UNITS or current_lines + section_lines > MAX_LINES):
        parts.append(current)
        current = []
        current_units = 0
        current_lines = 0

    # Fallback for an oversized single section: split by lines into safe pieces.
    if section_units > MAX_UNITS or section_lines > MAX_LINES:
        if current:
            parts.append(current)
            current = []
            current_units = 0
            current_lines = 0
        piece = []
        piece_units = 0
        for line in section:
            line_text = line + "\n"
            line_units = code_units(line_text)
            if piece and (piece_units + line_units > MAX_UNITS or len(piece) >= MAX_LINES):
                parts.append(piece)
                piece = []
                piece_units = 0
            piece.append(line)
            piece_units += line_units
        if piece:
            parts.append(piece)
        continue

    current.extend(section)
    current_units += section_units
    current_lines += section_lines

if current:
    parts.append(current)

if part > len(parts) or not parts[part - 1]:
    sys.exit(0)

# Claude Code runs sibling hooks in parallel and appends results in completion order.
# Stagger parts so part 1 always lands before part 2, etc. (still well under timeout).
time.sleep(0.3 * (part - 1))

body = "\n".join(parts[part - 1]) + "\n"
if part == 1:
    banner = (
        f"BETTER-EXPLAIN ALWAYS-ON — FULL SKILL (part 1/{len(parts)}): "
        f"The complete better-explain SKILL.md below applies to every response in this session. "
        f"Delete {flag_path} to turn always-on off. "
        f"Reference files live in {skill_dir}/references/ and can be read on demand as SKILL.md directs.\n\n"
    )
else:
    banner = f"BETTER-EXPLAIN ALWAYS-ON — FULL SKILL (part {part}/{len(parts)}, continued):\n\n"

sys.stdout.write(banner + body)
PY
