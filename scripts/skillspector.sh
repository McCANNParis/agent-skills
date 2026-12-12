#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "usage: $0 check|baseline SKILLS_DIR..." >&2
  exit 2
}

[ $# -ge 2 ] || usage
mode=$1
shift
case $mode in check | baseline) ;; *) usage ;; esac

root=$(git rev-parse --show-toplevel)
cd "$root"
baselines=.skillspector
mkdir -p "$baselines"
failed=()
count=0

for parent in "$@"; do
  parent=${parent%/}
  for skill in "$parent"/*/; do
    skill=${skill%/}
    [ -f "$skill/SKILL.md" ] || continue
    count=$((count + 1))
    rel=$skill
    baseline="$baselines/${rel//\//__}.yaml"
    if [ "$mode" = baseline ]; then
      skillspector baseline "$skill" --no-llm -o "$baseline" \
        --reason "Reviewed when the SkillSpector check was added" >/dev/null
      echo "baseline $rel"
      continue
    fi
    args=(scan "$skill" --no-llm --format markdown --fail-on-findings)
    [ -f "$baseline" ] && args+=(--baseline "$baseline")
    if ! out=$(skillspector "${args[@]}" 2>&1); then
      failed+=("$rel")
      echo "::group::$rel"
      echo "$out"
      echo "::endgroup::"
    else
      echo "ok $rel"
    fi
  done
done

[ "$count" -gt 0 ] || { echo "no skills found under: $*" >&2; exit 1; }
if [ ${#failed[@]} -gt 0 ]; then
  echo "SkillSpector found new findings in: ${failed[*]}" >&2
  exit 1
fi
