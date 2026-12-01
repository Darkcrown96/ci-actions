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
   - Create labels: `inbox`, `ready-for-agent`, `in-progress`, `blocked`, `needs-review`, `in-dev`, `spec`, `release`, `bug`, `feature`, `refactor`, `chore`, `bump:minor`, `bump:major`.
   - **Zero-PAT branch protection note:** `main` can enforce *Require a pull request before merging* (only `git tag` is pushed to `main`); do **not** enable *Require a pull request* on `dev` if you want to stay Zero-PAT (`version-bump` pushes directly to `dev`).

---

## The 3 Moments / Reusable Workflows

| Caller File | Trigger | Reusable Target | What It Does |
| :--- | :--- | :--- | :--- |
| `pr-checks.yml` | PR opened/updated (`dev`, `main`) | `pr-checks.yml@v1` | Runs `pr-guard` (`Closes #ID` with bot exemption, blocks `feat -> main` and `bump:*` on `main`, checks duplicate tag) + your stack `test` job + optional Docker verify & `docker-smoke-test`. |
| `dev-on-merge.yml` | Human Squash & merge to `dev` *(or manual `workflow_dispatch`)* | `dev-on-merge.yml@v1` | Queued (`cancel-in-progress: false`). On merge: bumps pure SemVer (`patch` / `bump:minor` / `bump:major`) across `VERSION` and manifests → checks out `new_sha` → marks all `Closes #ID` issues `in-dev` → optional Docker `:dev` + GHCR cleanup → optional `dev` Pre-release binaries. On manual dispatch: skips bump/`in-dev`, builds checked OSes into rolling `dev` Pre-release in **Releases**. |
| `main-release.yml` | Human Merge commit `dev -> main` | `main-release.yml@v1` | Single release orchestrator, queued (`cancel-in-progress: false`). Pushes `git tag vX.Y.Z` only (zero commits on `main`, zero merge-back) + publishes GitHub Release with changelog from Conventional Commits + 1 Docker build `:X.Y.Z`/`:latest` with GHCR cleanup + optional multi-OS binaries & `SHA256SUMS.txt` attached directly to Release `vX.Y.Z`. |

---

## Key Inputs Reference

| Input | Workflow(s) | Default | Description |
| :--- | :--- | :--- | :--- |
| `mode` | `pr-checks` | `dev-main` | `dev-main` (standard) or `main-only` (lightweight PR-to-main repos). |
| `docker` | all 3 | `false` | Enables Docker verify (`pr-checks`), `:dev` push (`dev-on-merge`), or `:X.Y.Z`+`:latest` push (`main-release`) + mandatory untagged GHCR cleanup. |
| `smoke-test` | all 3 | `false` | Runs `docker-smoke-test` (`smoke-mode: cli\|http`, `smoke-args`, `smoke-port`, `smoke-path`) before pushing. |
| `binaries` | `dev-on-merge`, `main-release` | `none` | `none`, `go`, `rust`, or `custom`. Binaries are **always** published to **Releases** (never CI artifacts). |
| `binaries-on-merge` | `dev-on-merge` | `false` | Keep `false` by default to save 10x macOS runner minutes; trigger manual `workflow_dispatch` on `dev` with OS checkboxes when testing executables. |
| `version-files` | `dev-on-merge` | `""` | Blank auto-detects `VERSION`, `package.json`, `pyproject.toml`, `Cargo.toml`, `tauri.conf.json`. Pass comma-separated paths for extra files (e.g. `internal/version.go,pkg/version.py`). |

---

## Internal Actions (`actions/`)

- `pr-guard/` — PR validation & bot exemption (`dependabot[bot]`, `renovate[bot]`).
- `version-bump/` — Pure SemVer bump + multi-file manifest sync + `new_sha` output.
- `issue-mark-in-dev/` — Loops over all `Closes #<id>` references (batch-compatible, clean skip for bots).
- `docker-build-push/` — Buildx + GHCR lowercase tags + mandatory `actions/delete-package-versions@v5` cleanup.
- `docker-smoke-test/` — CLI (`--version`) or HTTP (`GET /health` with retry) verification.
- `auto-release/` — GitHub Release `vX.Y.Z` changelog generator & rolling `dev` Pre-release manager.
- `prepare-os-matrix/` — Dynamic OS build matrix (`macos-14`, `macos-15-intel`, `windows-latest`, `ubuntu-latest`).
