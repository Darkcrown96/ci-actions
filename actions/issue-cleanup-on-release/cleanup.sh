#!/usr/bin/env bash
set -euo pipefail

PREV_TAG=$(git tag --sort=-v:refname | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | grep -vx "$RELEASE_TAG" | head -n 1 || true)
if [ -n "$PREV_TAG" ]; then
  RANGE="${PREV_TAG}..${RELEASE_TAG}"
else
  RANGE="${RELEASE_TAG}"
fi

PR_BODY=$(jq -r '.pull_request.body // ""' "$GITHUB_EVENT_PATH" 2>/dev/null || echo "")

mapfile -t ISSUE_IDS < <(
  {
    git log "$RANGE" --no-merges --format="%B"
    printf '\n%s\n' "$PR_BODY"
  } \
    | grep -oiE '(close[sd]?|fix(e[sd])?|resolve[sd]?)[[:space:]]+#[0-9]+' \
    | grep -oE '[0-9]+' \
    | sort -un
)

if [ "${#ISSUE_IDS[@]}" -eq 0 ]; then
  echo "No referenced issues found for release ${RELEASE_TAG}. Nothing to clean up."
  exit 0
fi

STATE_LABELS=("in-dev" "needs-review" "in-progress" "ready-for-agent" "blocked")

for ID in "${ISSUE_IDS[@]}"; do
  echo "Cleaning state labels on released issue #${ID}..."
  for LBL in "${STATE_LABELS[@]}"; do
    gh api -X DELETE "repos/${REPO}/issues/${ID}/labels/${LBL}" >/dev/null 2>&1 || true
  done
done

echo "Cleaned state labels on ${#ISSUE_IDS[@]} released issue(s)."
