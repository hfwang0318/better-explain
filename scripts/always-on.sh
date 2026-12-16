#!/usr/bin/env sh
# SessionStart hook: when the user opts in by creating $CLAUDE_CONFIG_DIR/.better-explain-always
# (default ~/.claude/.better-explain-always), inject the full better-explain SKILL.md body.
# The hook is registered with matcher "startup|resume|clear|compact", so the complete
# ruleset is re-injected after context compaction instead of relying on the summary.
# Never block session start: any failure exits 0 silently.

claude_dir="${CLAUDE_CONFIG_DIR:-${CLAUDE_HOME:-$HOME/.claude}}"
flag_path="$claude_dir/.better-explain-always"

# Only fire when the user has opted in.
[ -f "$flag_path" ] || exit 0

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
skill_path="$script_dir/../skills/better-explain/SKILL.md"
# Backward compatibility for an older flat layout.
[ -f "$skill_path" ] || skill_path="$script_dir/../SKILL.md"
[ -f "$skill_path" ] || exit 0

# Strip a leading YAML frontmatter block (--- ... --- at the top of the file).
# An unterminated fence is not frontmatter, so keep the whole file in that case.
body=$(awk '
  NR == FNR {
    if (NR == 1 && $0 ~ /^---[[:space:]]*$/) { in_fm = 1; next }
    if (in_fm && $0 ~ /^---[[:space:]]*$/)   { in_fm = 0; closed = 1 }
    next
  }
  FNR == 1 { strip = closed }
  strip && FNR == 1 && $0 ~ /^---[[:space:]]*$/ { skipping = 1; next }
  skipping && $0 ~ /^---[[:space:]]*$/          { skipping = 0; next }
  !skipping { print }
' "$skill_path" "$skill_path" | sed '/./,$!d') || exit 0

printf 'BETTER-EXPLAIN ALWAYS-ON: the full better-explain skill below applies to every response in this session. Delete %s to turn always-on off.\n\n%s\n' \
  "$flag_path" "$body"
