#!/usr/bin/env bash
set -euo pipefail

MODE="${CLEANUP_MODE:-dev-main}"
PR_BODY=$(jq -r '.pull_request.body // ""' "$GITHUB_EVENT_PATH" 2>/dev/null || echo "")

# Remove PR review state labels present on the merged PR
PR_NUMBER=$(jq -r '.pull_request.number // empty' "$GITHUB_EVENT_PATH" 2>/dev/null || true)
if [ -n "$PR_NUMBER" ]; then
  while IFS= read -r LBL; do
    [ -n "$LBL" ] || continue
    echo "Removing PR label '${LBL}' from PR #${PR_NUMBER}..."
    if ! ERR=$(gh api -X DELETE "repos/${REPO}/issues/${PR_NUMBER}/labels/${LBL}" 2>&1); then
      echo "::warning::Failed to remove label '${LBL}' from PR #${PR_NUMBER}: ${ERR}"
    fi
  done < <(
    jq -r '.pull_request.labels[]?.name | select(. == "review:pending" or . == "review:changes-requested" or . == "review:ready")' "$GITHUB_EVENT_PATH" 2>/dev/null || true
  )
fi

COMMIT_TEXT=""
if [ -n "${RELEASE_TAG:-}" ]; then
  PREV_TAG=$(git tag --sort=-v:refname | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | grep -vx "$RELEASE_TAG" | head -n 1 || true)
  if [ -n "$PREV_TAG" ]; then
    RANGE="${PREV_TAG}..${RELEASE_TAG}"
  else
    RANGE="${RELEASE_TAG}"
  fi
  COMMIT_TEXT=$(git log "$RANGE" --no-merges --format="%B")
elif [ "$MODE" = "main-only" ]; then
  COMMIT_TEXT=$(git log -1 --format="%B")
else
  PREV_TAG=$(git tag --sort=-v:refname | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -n 1 || true)
  if [ -n "$PREV_TAG" ]; then
    COMMIT_TEXT=$(git log "${PREV_TAG}..HEAD" --no-merges --format="%B")
  else
    COMMIT_TEXT=$(git log HEAD --no-merges --format="%B")
  fi
fi

mapfile -t ISSUE_IDS < <(
  {
    printf '%s\n' "$COMMIT_TEXT"
    printf '\n%s\n' "$PR_BODY"
  } \
    | grep -oiE '(close[sd]?|fix(e[sd])?|resolve[sd]?)[[:space:]]+#[0-9]+' \
    | grep -oE '[0-9]+' \
    | sort -un
)

if [ "${#ISSUE_IDS[@]}" -eq 0 ]; then
  echo "No referenced issues found for cleanup (tag='${RELEASE_TAG:-none}', mode='${MODE}')."
  exit 0
fi

STATE_LABELS=("in-dev" "needs-review" "in-progress" "ready-for-agent" "blocked")

for ID in "${ISSUE_IDS[@]}"; do
  echo "Cleaning state labels on issue #${ID}..."
  for LBL in "${STATE_LABELS[@]}"; do
    gh api -X DELETE "repos/${REPO}/issues/${ID}/labels/${LBL}" >/dev/null 2>&1 || true
  done
done

echo "Cleaned state labels on ${#ISSUE_IDS[@]} issue(s)."
