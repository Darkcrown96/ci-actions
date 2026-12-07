#!/usr/bin/env bash
set -euo pipefail

if [ "${EVENT_NAME:-}" != "pull_request" ]; then
  echo "Not a pull_request event (${EVENT_NAME:-unknown}); skipping pr-guard."
  exit 0
fi

MODE="${GUARD_MODE:-dev-main}"
if [ "$MODE" != "dev-main" ] && [ "$MODE" != "main-only" ]; then
  echo "::error::Invalid pr-guard mode '$MODE'. Expected 'dev-main' or 'main-only'."
  exit 1
fi

BASE_REF=$(jq -r '.pull_request.base.ref // ""' "$GITHUB_EVENT_PATH")
HEAD_REF=$(jq -r '.pull_request.head.ref // ""' "$GITHUB_EVENT_PATH")
PR_BODY=$(jq -r '.pull_request.body // ""' "$GITHUB_EVENT_PATH")
PR_AUTHOR=$(jq -r '.pull_request.user.login // ""' "$GITHUB_EVENT_PATH")
LABELS=$(jq -r '[.pull_request.labels[]?.name] | join("\n")' "$GITHUB_EVENT_PATH")

echo "PR Guard — mode=$MODE | $HEAD_REF -> $BASE_REF | author=$PR_AUTHOR"

IS_BOT=false
case "$PR_AUTHOR" in
  "dependabot[bot]"|"renovate[bot]"|"app/dependabot"|"app/renovate")
    IS_BOT=true
    ;;
esac

has_closes_ref() {
  printf '%s\n' "$PR_BODY" | grep -qiE '(^|[[:space:]])(close[sd]?|fix(e[sd])?|resolve[sd]?)[[:space:]]+#[0-9]+'
}

has_bump_label() {
  printf '%s\n' "$LABELS" | grep -qE '^bump:(minor|major|patch)$'
}

has_skip_release() {
  printf '%s\n' "$LABELS" | grep -qx "skip-release"
}

if has_skip_release && has_bump_label; then
  echo "::error::Labels 'skip-release' and 'bump:*' are mutually exclusive. Remove one of them."
  exit 1
fi

if [ "$MODE" = "main-only" ]; then
  if [ "$BASE_REF" != "main" ]; then
    echo "::error::In 'main-only' mode, PRs must target 'main' (got '$BASE_REF')."
    exit 1
  fi
  if [ "$IS_BOT" = "false" ] && ! has_closes_ref; then
    echo "::error::PR body must include at least one 'Closes #<id>' reference."
    exit 1
  fi
  echo "PR Guard passed (main-only)."
  exit 0
fi

# mode == dev-main
if [ "$BASE_REF" = "dev" ]; then
  if [ "$IS_BOT" = "true" ]; then
    echo "Bot PR ($PR_AUTHOR) targeting dev: exempt from 'Closes #<id>' requirement."
  elif ! has_closes_ref; then
    echo "::error::PR targeting 'dev' must include at least one 'Closes #<id>' reference in the PR body."
    exit 1
  fi
  echo "PR Guard passed (dev-main -> dev)."
  exit 0
fi

if [ "$BASE_REF" = "main" ]; then
  if [ "$HEAD_REF" != "dev" ]; then
    echo "::error::Direct PRs from '$HEAD_REF' to 'main' are forbidden in 'dev-main' mode. Merge into 'dev' first, then open a Release PR 'dev -> main'."
    exit 1
  fi
  if has_bump_label; then
    echo "::error::Labels 'bump:*' are forbidden on PRs targeting 'main'. Apply bump labels only on PRs targeting 'dev'."
    exit 1
  fi
  if has_skip_release; then
    echo "PR Guard passed (dev-main -> main, skip-release sync only)."
    exit 0
  fi
  if [ ! -f VERSION ]; then
    echo "::error::VERSION file is missing in repository root."
    exit 1
  fi
  VER=$(tr -d '[:space:]' < VERSION)
  if ! printf '%s' "$VER" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$'; then
    echo "::error::VERSION '$VER' is not pure SemVer (X.Y.Z)."
    exit 1
  fi
  if [ "$VER" = "0.0.0" ]; then
    echo "::error::VERSION is still 0.0.0. Merge at least one PR into 'dev' before releasing to 'main'."
    exit 1
  fi
  if git rev-parse -q --verify "refs/tags/v${VER}" >/dev/null 2>&1; then
    echo "::error::Release tag 'v${VER}' already exists! Bump version on 'dev' before releasing to 'main'."
    exit 1
  fi
  echo "PR Guard passed (dev-main -> main, ready for tag v${VER})."
  exit 0
fi

echo "PR targets non-guarded branch '$BASE_REF'; skipping."
