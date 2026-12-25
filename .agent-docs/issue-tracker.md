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
- **Set PR review label:** `gh pr edit <pr_number> --remove-label "<other_1>,<other_2>" --add-label "<target_review_label>"` *(comma-separated with no spaces, or repeat `--remove-label`; mutually exclusive among `review:pending`, `review:changes-requested`, `review:ready`; preserves custom labels)*

## Label Dictionary & Ownership
| Label | Group | Owner | Rule |
| :--- | :--- | :--- | :--- |
| `inbox` | State | Human / AI | Raw note, out-of-scope bug, or review follow-up. Ignored by `/git-implement`. |
| `ready-for-agent` | State | AI (after Human OK) | Actionable contract sized for 1 context window. Only entry point for new `/git-implement`. |
| `in-progress` | State | AI (`/git-implement`) | Replaces `ready-for-agent` on claim (or `needs-review` on post-review fix). |
| `blocked` | State | AI (`/git-implement`) | Replaces `in-progress` + comment explaining blocker; stops execution. |
| `needs-review` | State | AI (`/git-implement`) | Replaces `in-progress` ONLY after PR is open and PR CI is green. |
| `spec` | Structural | Human / AI | Parent container split into sub-issues by `/git-to-tickets`. Ignored by `/git-implement`. |
| `review:pending` | Review PR | AI (`/git-implement`) | Mutually exclusive PR review state. Set once local checks and PR CI are green (Modes A/B/C), replacing any prior `review:*` label. |
| `review:changes-requested` | Review PR | AI (`/git-review`) | Mutually exclusive PR review state. Set when `/git-review` verdict is `Fix obbligatori prima del merge`, replacing any prior `review:*` label. |
| `review:ready` | Review PR | AI (`/git-review`) | Mutually exclusive PR review state. Set when `/git-review` verdict is `Pronto al merge`, replacing any prior `review:*` label (Human-Only Merge Gate still applies). |
| `bug`, `feature`, `refactor`, `chore` | Type | Human / AI | Classification & filtering; orthogonal to state labels. |

## Lifecycle Rules
- Never run `gh issue close` manually for implemented work: issues close automatically via `Closes #<id>` on merge into `main` (this repo has no `main-release` workflow, so state labels such as `needs-review` are not auto-cleaned). **Sole exception:** closing redundant or absorbed issues as **duplicate** during `/git-refine` via **Close as duplicate**, strictly after explicit human confirmation.
- Never implement an issue missing `ready-for-agent` (except post-review fixes on an open `needs-review` PR explicitly selected by the user).
- A `blocked_by` dependency is resolved when the blocking issue is `closed`.
