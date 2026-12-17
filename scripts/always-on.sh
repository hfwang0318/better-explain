#!/usr/bin/env sh
# SessionStart hook: when the user opts in by creating $CLAUDE_CONFIG_DIR/.better-explain-always
# (default ~/.claude/.better-explain-always), inject the compact always-on ruleset
# (hooks/always-on.md). Kept well below Claude Code's hook additionalContext limit
# (8000 characters / 200 lines) so the complete ruleset is never truncated.
# The hook is registered with matcher "startup|resume|clear|compact", so it is
# re-injected after context compaction.
# Never block session start: any failure exits 0 silently.

claude_dir="${CLAUDE_CONFIG_DIR:-${CLAUDE_HOME:-$HOME/.claude}}"
flag_path="$claude_dir/.better-explain-always"

# Only fire when the user has opted in.
[ -f "$flag_path" ] || exit 0

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
context_path="$script_dir/../hooks/always-on.md"
[ -f "$context_path" ] || exit 0

body=$(cat "$context_path") || exit 0
# Strip leading blank lines so the output starts cleanly with the ruleset.
body=$(printf '%s\n' "$body" | sed '/./,$!d') || exit 0

printf 'BETTER-EXPLAIN ALWAYS-ON: the complete better-explain ruleset below applies to every response in this session. Delete %s to turn always-on off.\n\n%s\n' \
  "$flag_path" "$body"
