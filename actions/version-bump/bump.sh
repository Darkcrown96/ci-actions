#!/usr/bin/env bash
set -euo pipefail

if [ ! -f VERSION ]; then
  echo "::error::VERSION file not found in repository root."
  exit 1
fi

CURRENT=$(tr -d '[:space:]' < VERSION)
if ! printf '%s' "$CURRENT" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+$'; then
  echo "::error::VERSION '$CURRENT' is not valid pure SemVer (X.Y.Z)."
  exit 1
fi

LABELS=$(jq -r '[.pull_request.labels[]?.name] | join("\n")' "$GITHUB_EVENT_PATH")

if printf '%s\n' "$LABELS" | grep -qx "bump:major"; then
  BUMP="major"
elif printf '%s\n' "$LABELS" | grep -qx "bump:minor"; then
  BUMP="minor"
else
  BUMP="patch"
fi

IFS='.' read -r MAJOR MINOR PATCH <<< "$CURRENT"
case "$BUMP" in
  major) MAJOR=$((MAJOR + 1)); MINOR=0; PATCH=0 ;;
  minor) MINOR=$((MINOR + 1)); PATCH=0 ;;
  patch) PATCH=$((PATCH + 1)) ;;
esac

NEW_VERSION="${MAJOR}.${MINOR}.${PATCH}"
echo "Version bump ($BUMP): $CURRENT -> $NEW_VERSION"

printf '%s\n' "$NEW_VERSION" > VERSION
CHANGED_FILES=("VERSION")

sync_file() {
  local f="$1"
  [ -f "$f" ] || return 0
  case "$f" in
    VERSION)
      return 0
      ;;
    *package.json)
      tmp=$(mktemp)
      jq --arg v "$NEW_VERSION" '.version = $v' "$f" > "$tmp" && mv "$tmp" "$f"
      CHANGED_FILES+=("$f")
      ;;
    *tauri.conf.json)
      tmp=$(mktemp)
      jq --arg v "$NEW_VERSION" 'if has("version") then .version = $v elif (.package? | has("version")) then .package.version = $v else . end' "$f" > "$tmp" && mv "$tmp" "$f"
      CHANGED_FILES+=("$f")
      ;;
    *pyproject.toml|*Cargo.toml)
      python3 - "$f" "$NEW_VERSION" <<'PY'
import re, sys, pathlib
p = pathlib.Path(sys.argv[1])
ver = sys.argv[2]
txt = p.read_text(encoding="utf-8")
new_txt, count = re.subn(r'^(version\s*=\s*")[^"]+(")', rf'\g<1>{ver}\g<2>', txt, count=1, flags=re.MULTILINE)
if count:
    p.write_text(new_txt, encoding="utf-8")
PY
      CHANGED_FILES+=("$f")
      ;;
    *version.py|*__init__.py)
      python3 - "$f" "$NEW_VERSION" <<'PY'
import re, sys, pathlib
p = pathlib.Path(sys.argv[1])
ver = sys.argv[2]
txt = p.read_text(encoding="utf-8")
new_txt, count = re.subn(r'^(__version__\s*=\s*["\'])[^"\']+(["\'])', rf'\g<1>{ver}\g<2>', txt, count=1, flags=re.MULTILINE)
if count:
    p.write_text(new_txt, encoding="utf-8")
PY
      CHANGED_FILES+=("$f")
      ;;
    *constants.go|*version.go)
      python3 - "$f" "$NEW_VERSION" <<'PY'
import re, sys, pathlib
p = pathlib.Path(sys.argv[1])
ver = sys.argv[2]
txt = p.read_text(encoding="utf-8")
new_txt, count = re.subn(r'((?:App)?Version\s*=\s*")[^"]+(")', rf'\g<1>{ver}\g<2>', txt, count=1)
if count:
    p.write_text(new_txt, encoding="utf-8")
PY
      CHANGED_FILES+=("$f")
      ;;
    *)
      echo "::warning::Skipping unsupported version file pattern: $f"
      ;;
  esac
}

# Auto-detect common root/standard version files
for candidate in package.json pyproject.toml Cargo.toml src-tauri/tauri.conf.json tauri.conf.json; do
  sync_file "$candidate"
done

# Optional explicit comma-separated files
if [ -n "${VERSION_FILES_INPUT:-}" ]; then
  IFS=',' read -ra EXTRA_FILES <<< "$VERSION_FILES_INPUT"
  for raw in "${EXTRA_FILES[@]}"; do
    trimmed=$(printf '%s' "$raw" | xargs)
    [ -n "$trimmed" ] && sync_file "$trimmed"
  done
fi

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

TARGET_BRANCH="${TARGET_BRANCH:-dev}"
# Stage only touched version files
git add -- "${CHANGED_FILES[@]}"
git commit -m "chore(release): bump version to ${NEW_VERSION}"
git push origin "HEAD:${TARGET_BRANCH}"

NEW_SHA=$(git rev-parse HEAD)
echo "Pushed ${NEW_VERSION} to ${TARGET_BRANCH} at commit ${NEW_SHA}"
echo "version=${NEW_VERSION}" >> "$GITHUB_OUTPUT"
echo "new_sha=${NEW_SHA}" >> "$GITHUB_OUTPUT"
