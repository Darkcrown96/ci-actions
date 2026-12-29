# Glossary

Canonical domain terms for this repository. Use these exact names in specs, issues, code, and tests.

| Term | Meaning | Not to be confused with |
| :--- | :--- | :--- |
| **Reusable workflow** | A `workflow_call` workflow in `.github/workflows/` consumed by repos through `uses: Darkcrown96/ci-actions/.github/workflows/<file>@v1`. | Caller template in `templates/`. |
| **Caller template** | Thin workflow in `templates/` that consumers copy into their own `.github/workflows/`. | Reusable workflow. |
| **Composite action** | Action in `actions/<name>/action.yml` (+ script) invoked by reusable workflows. | Reusable workflow. |
| **`@v1`** | Floating major tag that consumers pin; moved automatically to the latest `v1.x.y` by `.github/workflows/release-v1.yml` on merge to `main` (unless `skip-release` or `bump:major` is applied). | A `v1.x.y` release tag. |
