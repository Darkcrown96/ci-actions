# ci-actions (`@v1`)

Reusable GitHub Actions workflows & composite actions for the Issue-Driven Pure-SemVer Git workflow (**Zero-PAT**, **Human-Only Merge Gate**).

This repository is the **single source of truth** for CI logic and caller templates across all GitHub repositories under `Darkcrown96`.

---

## Quick Manual Setup (60 Seconds, No AI Required)

1. Copy the 3 caller workflows from [`templates/`](templates/) into `.github/workflows/` of your repository:
   - `pr-checks.yml`
   - `dev-on-merge.yml` *(if your project has no binaries, you can omit `workflow_dispatch` and `dispatch-*` inputs)*
   - `main-release.yml` *(and `release-binaries-custom.yml` only if `binaries: custom`)*
2. Copy [`templates/dependabot.yml`](templates/dependabot.yml) into `.github/dependabot.yml` (keeps `target-branch: "dev"` in `dev-main` mode; add your stack's package ecosystem such as `gomod`, `npm`, `cargo`, `pip`).
3. Create `VERSION` in the repository root with `0.0.0`.
4. Add your stack's locked test commands inside the `test` job of `.github/workflows/pr-checks.yml`.
5. Configure your repository settings on GitHub:
   - Keep **Automatically delete head branches** **disabled** (`delete_branch_on_merge: false`) in `dev-main` mode so `dev` is never deleted on `dev -> main` releases (`dev-on-merge.yml` automatically deletes merged `feat/*` branches instead; in `main-only` mode you can enable `delete_branch_on_merge: true`).
   - Under **Allow squash merging**, select **Default to pull request title and description** (`PR_TITLE` + `PR_BODY`) so `Closes #<id>` and Conventional Commit prefixes are always preserved on `dev`.
   - Create labels: `inbox`, `ready-for-agent`, `in-progress`, `blocked`, `needs-review`, `in-dev` *(dev-main only)*, `review:pending`, `review:changes-requested`, `review:ready`, `spec`, `release` *(dev-main only)*, `bug`, `feature`, `refactor`, `chore`, `bump:minor`, `bump:major`, `skip-release`.
   - **Zero-PAT branch protection note:** in `dev-main`, `main` can enforce *Require a pull request before merging* (only `git tag` is pushed to `main`), while `dev` must not enforce *Require a pull request* (`version-bump` pushes directly to `dev`). In `main-only`, `main` must not enforce *Require a pull request* (`version-bump` pushes directly to `main`).

---

## The 3 Moments / Reusable Workflows

| Caller File | Trigger | Reusable Target | What It Does |
| :--- | :--- | :--- | :--- |
| `pr-checks.yml` | PR opened/updated (`dev`, `main`) | `pr-checks.yml@v1` | Runs `pr-guard` (`Closes #ID` with bot exemption, rejects `skip-release` + `bump:*`, blocks `feat -> main` and `bump:*` on `main` in `dev-main`, checks duplicate tag unless `skip-release`) + `release-pr-summary` (auto-labels `release` & summarizes `dev -> main`) + your stack `test` job + optional Docker verify & `docker-smoke-test`. |
| `dev-on-merge.yml` | PR closed on `dev` (merged or unmerged) *(or manual `workflow_dispatch`)* | `dev-on-merge.yml@v1` | Queued (`cancel-in-progress: false`). Caller requires `pull-requests: write` alongside `contents: write` and `issues: write`. On merge: bumps pure SemVer (`patch` / `bump:minor` / `bump:major`) across `VERSION` and manifests → checks out `new_sha` → marks all `Closes #ID` issues `in-dev` and removes `review:*` labels from the merged PR → deletes merged `feat/*` branch → optional Docker `:dev` + GHCR cleanup → optional `dev` Pre-release binaries. With label `skip-release`: skips bump, Docker `:dev`, and binaries while still marking issues `in-dev`, removing `review:*` labels from the merged PR, and deleting `feat/*`. On closed-unmerged PR: strips `review:*` labels only without checkout, bump, issue edits, branch deletion, or builds. |
| `main-release.yml` | PR closed on `main` (`dev -> main` in `dev-main`, or `feat/* -> main` in `main-only`) | `main-release.yml@v1` | Single release orchestrator, queued (`cancel-in-progress: false`). Caller requires `pull-requests: write` alongside `contents: write` and `issues: write`. On merge — in `dev-main`: pushes `git tag vX.Y.Z` only (zero commits on `main`); in `main-only`: runs `version-bump` on `main` then tags `vX.Y.Z`; always runs `issue-cleanup-on-release` (removes `in-dev`/`needs-review`/state labels from closed issues and `review:*` labels from the merged PR), publishes GitHub Release + changelog + optional Docker `:X.Y.Z`/`:latest` + binaries. With label `skip-release`: skips bump, tag, Release, Docker, and binaries — runs issue state and PR `review:*` label cleanup only. On closed-unmerged PR: strips `review:*` labels only without checkout, bump, tag, release, issue edits, or builds. |

---

## Key Inputs Reference

| Input | Workflow(s) | Default | Description |
| :--- | :--- | :--- | :--- |
| `mode` | `pr-checks`, `main-release` | `dev-main` | `dev-main` (standard) or `main-only` (PR-to-main with Continuous Delivery release & `skip-release`). |
| `docker` | all 3 | `false` | Enables Docker verify (`pr-checks`), `:dev` push (`dev-on-merge`), or `:X.Y.Z`+`:latest` push (`main-release`) + mandatory untagged GHCR cleanup. |
| `smoke-test` | all 3 | `false` | Runs `docker-smoke-test` (`smoke-mode: cli\|http`, `smoke-args`, `smoke-port`, `smoke-path`) before pushing. |
| `binaries` | `dev-on-merge`, `main-release` | `none` | `none`, `go`, `rust`, or `custom`. Binaries are **always** published to **Releases** (never CI artifacts). |
| `binaries-on-merge` | `dev-on-merge` | `false` | Keep `false` by default to save 10x macOS runner minutes; trigger manual `workflow_dispatch` on `dev` with OS checkboxes when testing executables. |
| `version-files` | `dev-on-merge`, `main-release` | `""` | Blank auto-detects `VERSION`, `package.json`, `pyproject.toml`, `Cargo.toml`, `tauri.conf.json`. Pass comma-separated paths for extra files (e.g. `internal/version.go,pkg/version.py`). |

---

## Internal Actions (`actions/`)

- `pr-guard/` — PR validation & bot exemption (`dependabot[bot]`, `renovate[bot]`).
- `version-bump/` — Pure SemVer bump + multi-file manifest sync + `new_sha` output.
- `issue-mark-in-dev/` — Loops over all `Closes #<id>` references (batch-compatible, clean skip for bots).
- `docker-build-push/` — Buildx + GHCR lowercase tags + mandatory `actions/delete-package-versions@v5` cleanup.
- `docker-smoke-test/` — CLI (`--version`) or HTTP (`GET /health` with retry) verification.
- `auto-release/` — GitHub Release `vX.Y.Z` changelog generator & rolling `dev` Pre-release manager.
- `prepare-os-matrix/` — Dynamic OS build matrix (`macos-14`, `macos-15-intel`, `windows-latest`, `ubuntu-latest`).

---

## Development

- Agent configuration & hard boundaries: [`.agent-docs/domain.md`](.agent-docs/domain.md)
- Domain glossary: [`GLOSSARY.md`](GLOSSARY.md)
- Architectural decisions: [`docs/adr/`](docs/adr/)
- Releases (`v1.x.y` + floating `@v1`) and label cleanup are automated by [`.github/workflows/release-v1.yml`](.github/workflows/release-v1.yml) on PR merge to `main` (human-gated via PR labels: default `patch`, `bump:minor`, `skip-release` to skip tagging while still cleaning labels, or `bump:major` to guard `@v1` for a manual `v2` release; closed-unmerged PRs automatically strip `review:*` labels).

Local verification (same checks as `lint.yml`):

```bash
actionlint .github/workflows/*.yml templates/pr-checks.yml templates/dev-on-merge.yml templates/main-release.yml templates/release-binaries-custom.yml
shellcheck actions/*/*.sh
python3 -m py_compile actions/*/*.py
```
