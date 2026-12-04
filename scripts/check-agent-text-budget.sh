#!/usr/bin/env bash
# Agent-text budget: keeps always-loaded agent instructions from growing back.
# Pruned via a blinded A/B/C ablation (Dec 2026): minimal root text scored as well as the full set.
# Overrides: AGENT_ROOT_MAX (bytes per root file), AGENT_TOTAL_MAX (bytes of all agent text).
set -u
ROOT_MAX=${AGENT_ROOT_MAX:-2048}; TOTAL_MAX=${AGENT_TOTAL_MAX:-8192}; SKILL_MAX=8192
fail=0; err() { echo "agent-text-budget: $*" >&2; fail=1; }
cd "$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
size() { wc -c < "$1" | tr -d ' '; }

total=0
for f in AGENTS.md CLAUDE.md GEMINI.md .cursorrules .windsurfrules .github/copilot-instructions.md; do
  [ -f "$f" ] || continue
  s=$(size "$f"); total=$((total + s))
  [ "$s" -le "$ROOT_MAX" ] || err "$f is $s bytes (max $ROOT_MAX). Move enforceable rules into checks; keep only judgment calls."
  # every backticked repo path the file names must exist (stale pointers send agents to missing files)
  grep -oE '`[A-Za-z0-9_.][A-Za-z0-9_./-]*(/|\.(md|php|ts|tsx|js|mjs|py|sh|json|ya?ml|sql|swift|rs|toml))`' "$f" | tr -d '`' | sort -u |
    while read -r p; do case "$p" in http*|*'*'*|.env*|node_modules*|vendor/*) continue;; esac
      [ -e "$p" ] && continue
      git check-ignore -q "$p" 2>/dev/null && continue                       # generated output
      case "$p" in */*) ;; *) git ls-files | grep -qE "(^|/)${p//./\\.}$" && continue;; esac  # bare filename found elsewhere
      echo "$f -> $p"; done > /tmp/abt.$$
  while read -r m; do err "dead path reference: $m"; done < /tmp/abt.$$; rm -f /tmp/abt.$$
done

# persona/command/skill trees that ablation showed were never opened
for d in .claude/agents .claude/commands .cursor/rules .agents/skills; do
  [ -d "$d" ] && [ -n "$(ls -A "$d" 2>/dev/null)" ] && err "$d/ re-added; ablation found these were never opened. Encode the rule as a check instead."
done

while IFS= read -r f; do
  s=$(size "$f"); total=$((total + s))
  [ "$s" -le "$SKILL_MAX" ] || err "$f is $s bytes (max $SKILL_MAX); split detail into references/ read on demand"
  head -1 "$f" | grep -q '^---$' && sed -n '2,/^---$/p' "$f" | grep -q '^name:' && sed -n '2,/^---$/p' "$f" | grep -q '^description:' \
    || err "$f lacks frontmatter with name and description"
done < <(git ls-files '*SKILL.md' 2>/dev/null)

[ "$total" -le "$TOTAL_MAX" ] || err "agent text totals $total bytes (max $TOTAL_MAX)"
[ "$fail" -eq 0 ] && echo "agent-text-budget: OK ($total bytes)"
exit $fail
