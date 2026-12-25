# CI/CD, Containers & Versioning Contract

## CI Configuration
- **CI Workflow:** `.github/workflows/lint.yml` (`actionlint`, YAML validation, `shellcheck`, `py_compile`), on `pull_request` and `push` to `main`.
- **Versioning:** manual tags `v1.x.y` plus the floating `@v1`, managed by the human. No `VERSION` file, no `version-bump`, no `main-release`.
- **CI watch commands:**
  - `gh run list --branch <branch> --limit 1`
  - `gh run watch <run_id> --exit-status`
  - `gh run view <run_id> --log-failed`

## Agent Invariants
- Never create, move or delete tags; never add a `VERSION` file.
- After pushing a PR branch, monitor `lint.yml` and iterate fixes until green before setting `needs-review`; never weaken or delete a check to force green.
- Update `README.md` and `templates/` whenever a reusable workflow input or label requirement changes.
