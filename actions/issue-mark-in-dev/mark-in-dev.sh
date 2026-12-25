#!/usr/bin/env bash
set -euo pipefail

PR_BODY=$(jq -r '.pull_request.body // ""' "$GITHUB_EVENT_PATH")

# Remove PR review state labels from the merged PR (feature PR in main-only/dev-main)
PR_NUMBER=$(jq -r '.pull_request.number // empty' "$GITHUB_EVENT_PATH" 2>/dev/null || true)
if [ -n "$PR_NUMBER" ]; then
  for LBL in "review:pending" "review:changes-requested" "review:ready"; do
    gh api -X DELETE "repos/${REPO}/issues/${PR_NUMBER}/labels/${LBL}" >/dev/null 2>&1 || true
  done
fi

# Extract ALL unique issue numbers referenced by Closes/Fixes/Resolves #<id>
mapfile -t ISSUE_IDS < <(
  printf '%s\n' "$PR_BODY" \
    | grep -oiE '(close[sd]?|fix(e[sd])?|resolve[sd]?)[[:space:]]+#[0-9]+' \
    | grep -oE '[0-9]+' \
    | sort -un
)

if [ "${#ISSUE_IDS[@]}" -eq 0 ]; then
  echo "No 'Closes #<id>' references found in PR body (e.g., Dependabot/Renovate PR). Skipping cleanly."
  exit 0
fi

for ID in "${ISSUE_IDS[@]}"; do
  echo "Marking issue #${ID} as in-dev..."
  # Remove needs-review / in-progress / ready-for-agent if present, add in-dev
  gh issue edit "$ID" --repo "$REPO" --add-label "in-dev"
  for OLD_LABEL in "needs-review" "in-progress" "ready-for-agent"; do
    gh api -X DELETE "repos/${REPO}/issues/${ID}/labels/${OLD_LABEL}" >/dev/null 2>&1 || true
  done
done

echo "Updated ${#ISSUE_IDS[@]} issue(s) to 'in-dev'."
