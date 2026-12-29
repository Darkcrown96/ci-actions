# CI/CD, Containers & Versioning Contract

## CI Configuration
- **PR Lint Workflow:** `.github/workflows/lint.yml` (`actionlint`, YAML validation, `shellcheck`, `py_compile`), on `pull_request` and `push` to `main`.
- **Release & Label Cleanup Workflow:** `.github/workflows/release-v1.yml`, triggered on `pull_request: types: [closed]` targeting `main` (serialized via `concurrency: { group: release-v1, cancel-in-progress: false }`):
  - `release-v1` (`merged == true`): validates PR labels (fails on `skip-release` + `bump:*`), computes and pushes the next `v1.x.y` tag (`patch` by default, `bump:minor` for `v1.<minor+1>.0`) plus force-updates the floating `v1` tag, then runs `./actions/issue-cleanup-on-release` (`mode: main-only`) to remove `review:*` from the merged PR and state labels from closed issues.
  - `skip-release`: skips `v1.x.y` creation and `v1` update, while still running `./actions/issue-cleanup-on-release`.
  - `bump:major`: never moves `v1` and never auto-creates `v2.0.0`; emits a `::warning::` with manual `v2` instructions and still runs `./actions/issue-cleanup-on-release`.
  - `cleanup-closed-pr` (`merged == false`, no checkout): removes only `review:*` labels from closed-unmerged PRs (non-blocking `::warning::` on error such as fork PRs) without touching tags, issues, or branches.
- **Versioning:** Git tags `v1.x.y` + floating `@v1` are the single source of truth. No `VERSION` file, no `version-bump`, no GitHub Releases.
- **CI watch commands:**
  - `gh run list --branch <branch> --limit 1`
  - `gh run watch <run_id> --exit-status`
  - `gh run view <run_id> --log-failed`

## Agent Invariants
- Never create, move or delete tags; never add a `VERSION` file; never apply human-only PR labels (`bump:minor`, `bump:major`, `skip-release`).
- After pushing a PR branch, monitor `lint.yml` and iterate fixes until green before setting `needs-review`; never weaken or delete a check to force green.
- Update `README.md` and `templates/` whenever a reusable workflow input or label requirement changes.
