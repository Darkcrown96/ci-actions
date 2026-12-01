#!/usr/bin/env bash
set -euo pipefail

if [ "${EVENT_NAME:-}" != "pull_request" ]; then
  exit 0
fi

BASE_REF=$(jq -r '.pull_request.base.ref // ""' "$GITHUB_EVENT_PATH")
HEAD_REF=$(jq -r '.pull_request.head.ref // ""' "$GITHUB_EVENT_PATH")
PR_NUM=$(jq -r '.pull_request.number // ""' "$GITHUB_EVENT_PATH")
EXISTING_BODY=$(jq -r '.pull_request.body // ""' "$GITHUB_EVENT_PATH")

if [ "$BASE_REF" != "main" ] || [ "$HEAD_REF" != "dev" ] || [ -z "$PR_NUM" ]; then
  exit 0
fi

# 1. Ensure 'release' label exists and apply it to the Release PR
gh label create "release" --repo "$REPO" --color "0052cc" --description "Release PR from dev to main" --force >/dev/null 2>&1 || true
gh pr edit "$PR_NUM" --repo "$REPO" --add-label "release" >/dev/null

VER=$(tr -d '[:space:]' < VERSION)
TAG="v${VER}"
PREV_TAG=$(git tag --sort=-v:refname | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -n 1 || true)

git fetch origin main --depth=1 >/dev/null 2>&1 || true
RANGE="origin/main..HEAD"

FEATS=$(git log "$RANGE" --no-merges --pretty=format:"- %s (%h)" | grep -E '^- feat(\([^)]+\))?:' || true)
FIXES=$(git log "$RANGE" --no-merges --pretty=format:"- %s (%h)" | grep -E '^- fix(\([^)]+\))?:' || true)
REFACTORS=$(git log "$RANGE" --no-merges --pretty=format:"- %s (%h)" | grep -E '^- refactor(\([^)]+\))?:' || true)
OTHERS=$(git log "$RANGE" --no-merges --pretty=format:"- %s (%h)" | grep -vE '^- (feat|fix|refactor)(\([^)]+\))?:' | grep -vE 'chore\(release\): bump version' || true)

# Extract all unique issue IDs closed by commits in origin/main..HEAD
mapfile -t ISSUE_IDS < <(
  git log "$RANGE" --no-merges --format="%B" \
    | grep -oiE '(close[sd]?|fix(e[sd])?|resolve[sd]?)[[:space:]]+#[0-9]+' \
    | grep -oE '[0-9]+' \
    | sort -un
)

SUMMARY_FILE=$(mktemp)
{
  echo "<!-- release-summary:start -->"
  if [ -n "$PREV_TAG" ]; then
    echo "## Release \`${TAG}\` (\`${PREV_TAG}\` → \`${TAG}\`)"
  else
    echo "## Release \`${TAG}\`"
  fi
  echo ""
  echo "### Modifiche & PR incluse da \`dev\`"
  echo ""
  if [ -n "$FEATS" ]; then
    echo "#### Features"
    printf '%s\n\n' "$FEATS"
  fi
  if [ -n "$FIXES" ]; then
    echo "#### Fixes"
    printf '%s\n\n' "$FIXES"
  fi
  if [ -n "$REFACTORS" ]; then
    echo "#### Refactoring"
    printf '%s\n\n' "$REFACTORS"
  fi
  if [ -n "$OTHERS" ]; then
    echo "#### Other Changes"
    printf '%s\n\n' "$OTHERS"
  fi

  if [ "${#ISSUE_IDS[@]}" -gt 0 ]; then
    echo "### Issue incluse (chiusura automatica al merge)"
    echo ""
    for ID in "${ISSUE_IDS[@]}"; do
      TITLE=$(gh issue view "$ID" --repo "$REPO" --json title --jq '.title' 2>/dev/null || echo "")
      if [ -n "$TITLE" ]; then
        echo "- Closes #${ID} — ${TITLE}"
      else
        echo "- Closes #${ID}"
      fi
    done
    echo ""
  fi

  echo "### Checklist Gate Umano"
  echo "- [ ] Verifica assenza di label \`bump:*\`"
  echo "- [ ] Mergia usando **Create a merge commit** (MAI Squash)"
  echo "<!-- release-summary:end -->"
} > "$SUMMARY_FILE"

NEW_BODY_FILE=$(mktemp)
EXISTING_BODY="$EXISTING_BODY" python3 - "$SUMMARY_FILE" "$NEW_BODY_FILE" <<'PY'
import os, re, sys, pathlib

existing = os.environ.get("EXISTING_BODY", "")
summary = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8").strip()

# Strip default untouched PR template boilerplate if present on a brand-new Release PR
if existing.strip().startswith("Closes #<id>") and "## Cosa cambia & Perché questo approccio" in existing:
    existing = ""

pattern = re.compile(r"<!-- release-summary:start -->.*?<!-- release-summary:end -->", re.DOTALL)
if pattern.search(existing):
    final = pattern.sub(summary, existing).strip()
elif existing.strip():
    final = existing.strip() + "\n\n---\n\n" + summary
else:
    final = summary

pathlib.Path(sys.argv[2]).write_text(final + "\n", encoding="utf-8")
PY

gh pr edit "$PR_NUM" --repo "$REPO" --body-file "$NEW_BODY_FILE" >/dev/null
echo "Updated Release PR #${PR_NUM} with label 'release' and summary for ${TAG} (${#ISSUE_IDS[@]} issue(s))."
