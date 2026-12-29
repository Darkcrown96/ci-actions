# Issue Tracker & Git Configuration

- **Primary Forge (SSOT Issue/PR):** github
- **Dual-Forge Mirror:** none
- **Repository:** `Darkcrown96/ci-actions`
- **Git Strategy:** `main-only`
- **Default branch:** `main`
- **Integration branch:** `main`
- **PR Template:** `.github/pull_request_template.md`

## Git Rules
- Always run `/git-sync` pre-flight before inspecting code or creating branches.
- Branch creation: `git fetch origin --prune && git checkout -b feat/<id>-<slug> origin/main`
- Human-Only Merge Gate: never approve or merge any PR; stop after PR CI is green and label `needs-review` is applied.
- Anti-derailment: if you spot an unrelated bug or refactor out of scope, open a new `inbox` issue instead of fixing it on the current branch.

## Commands (`gh` CLI)
- **Read issue:** `gh issue view <id> --json title,body,labels,state,author`
- **List inbox:** `gh issue list --label "inbox" --state open --json number,title,labels,author`
- **List open:** `gh issue list --state open --json number,title,labels`
- **List ready:** `gh issue list --label "ready-for-agent" --state open --json number,title,labels`
- **Create issue:** `gh issue create --title "<title>" --label "<labels>" --body-file -`
- **Update issue body:** `gh issue edit <id> --body-file -`
- **Update & promote:** `gh issue edit <id> --body-file - --remove-label inbox --add-label ready-for-agent`
- **Link blocker:** `gh api repos/Darkcrown96/ci-actions/issues/<blocked_id>/dependencies/blocked_by -F issue_id="$(gh api repos/Darkcrown96/ci-actions/issues/<blocker_id> --jq .id)"`
- **Close as duplicate (only after explicit human confirmation in `/git-refine`):** `gh issue edit <id> --remove-label inbox && gh issue close <id> --duplicate-of <target_id> --comment "<reason>"`
- **Claim:** `gh issue edit <id> --remove-label ready-for-agent --add-label in-progress`
- **Resume post-review fix:** `gh issue edit <id> --remove-label needs-review --add-label in-progress`
- **Mark needs-review:** `gh issue edit <id> --remove-label in-progress --add-label needs-review`
- **Report blocker:** `gh issue comment <id> --body "<details>" && gh issue edit <id> --remove-label in-progress --add-label blocked`
- **Open PR:** `gh pr create --base main --title "<prefix>: <title>" --body-file -`
- **Find open PR for issue:** `gh pr list --base main --state open --search "Closes #<id>" --json number,headRefName,url`
- **Set PR review label:** `gh pr edit <pr_number> --remove-label "<other_1>,<other_2>" --add-label "<target_review_label>"` *(comma-separated with no spaces, or repeat `--remove-label`; mutually exclusive among `review:pending`, `review:changes-requested`, `review:ready`; preserves `bump:*`, `skip-release`, and custom labels)*

## Label Dictionary & Ownership
| Label | Group | Owner | Rule |
| :--- | :--- | :--- | :--- |
| `inbox` | State | Human / AI | Raw note, out-of-scope bug, or review follow-up. Ignored by `/git-implement`. |
| `ready-for-agent` | State | AI (after Human OK) | Actionable contract sized for 1 context window. Only entry point for new `/git-implement`. |
| `in-progress` | State | AI (`/git-implement`) | Replaces `ready-for-agent` on claim (or `needs-review` on post-review fix). |
| `blocked` | State | AI (`/git-implement`) | Replaces `in-progress` + comment explaining blocker; stops execution. |
| `needs-review` | State | AI (`/git-implement`) | Replaces `in-progress` ONLY after PR is open and PR CI is green. |
| `spec` | Structural | Human / AI | Parent container split into sub-issues by `/git-to-tickets`. Ignored by `/git-implement`. |
| `review:pending` | Review PR | AI (`/git-implement`) | Mutually exclusive PR review state. Set once local checks and PR CI are green (Modes A/B/C), replacing any prior `review:*` label. Removed automatically by `release-v1.yml` when the PR is merged or closed. |
| `review:changes-requested` | Review PR | AI (`/git-review`) | Mutually exclusive PR review state. Set when `/git-review` verdict is `Fix obbligatori prima del merge`, replacing any prior `review:*` label. Removed automatically by `release-v1.yml` when the PR is merged or closed. |
| `review:ready` | Review PR | AI (`/git-review`) | Mutually exclusive PR review state. Set when `/git-review` verdict is `Pronto al merge`, replacing any prior `review:*` label (Human-Only Merge Gate still applies). Removed automatically by `release-v1.yml` when the PR is merged or closed. |
| `bug`, `feature`, `refactor`, `chore` | Type | Human / AI | Classification & filtering; orthogonal to state labels. |
| `bump:minor` | Versioning PR | **Human ONLY** | Applied on PRs to `main`: `release-v1.yml` tags `v1.<minor+1>.0` and moves floating `v1` (no label = `patch`, `v1.<minor>.<patch+1>`). AI NEVER applies it (may suggest in PR body). |
| `bump:major` | Versioning PR | **Human ONLY** | Applied on PRs to `main`: guards floating `v1` — `release-v1.yml` skips auto-tagging, cleans labels, and warns for manual `v2.0.0` / `v2` release. AI NEVER applies it. |
| `skip-release` | Release Control PR | **Human ONLY** | Applied on PRs to `main`: skips `v1.x.y` tag creation and `v1` update while still cleaning PR `review:*` and closed issue state labels. Mutually exclusive with `bump:*`. AI NEVER applies it. |

## Lifecycle Rules
- Never run `gh issue close` manually for implemented work: issues close automatically via `Closes #<id>` on merge into `main`, and `.github/workflows/release-v1.yml` automatically removes workflow state labels from closed issues and `review:*` labels from merged/closed PRs. **Sole exception:** closing redundant or absorbed issues as **duplicate** during `/git-refine` via **Close as duplicate**, strictly after explicit human confirmation.
- Never implement an issue missing `ready-for-agent` (except post-review fixes on an open `needs-review` PR explicitly selected by the user).
- A `blocked_by` dependency is resolved when the blocking issue is `closed`.
