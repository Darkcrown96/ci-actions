# Repo Agent Map

## Knowledge Paths
- **Glossary:** `GLOSSARY.md`
- **ADRs:** `docs/adr/` (`NNNN-kebab-title.md`)
- **Project README:** `README.md`
- **Tracker config:** `.agent-docs/issue-tracker.md`
- **CI contract:** `.agent-docs/ci-release.md`

## Local Verification Commands
- **Test:** `python3 -m py_compile actions/*/*.py`
- **Lint / Typecheck:** `actionlint .github/workflows/*.yml templates/pr-checks.yml templates/dev-on-merge.yml templates/main-release.yml templates/release-binaries-custom.yml && shellcheck actions/*/*.sh && python3 -c "import pathlib,yaml; [yaml.safe_load(p.read_text()) for p in [*pathlib.Path('actions').glob('*/action.yml'), pathlib.Path('.github/dependabot.yml'), pathlib.Path('templates/dependabot.yml')]]"`
- **Build / Dry-run:** `N/A (reusable workflows and composite actions; validated by lint.yml)`

## Hard Boundaries
- This repository is the single source of truth for `ci-actions@v1`: every consumer repo under `Darkcrown96` pins `@v1`. Changes to `.github/workflows/*.yml`, `actions/**` and `templates/**` must stay backward compatible with existing callers (new inputs need defaults).
- Release tags (`v1.x.y` and floating `@v1`) are managed by `.github/workflows/release-v1.yml` on human merge to `main` (controlled by human PR labels `bump:minor`, `skip-release`, or manual `v2` guard on `bump:major`): never create or move tags manually, never add a `VERSION` file, and never apply `bump:*` or `skip-release` labels.
- Local actions invoked by reusable workflows use `Darkcrown96/ci-actions/actions/<name>@v1`: a fix becomes visible to consumers once `release-v1.yml` moves `@v1` on merge to `main` (skipped when `skip-release` or `bump:major` is applied).
- Keep `README.md` (inputs table, label list, "3 Moments" table) and `templates/` in sync with workflow inputs.
- Never use `|| true` or weaken a lint check to force green CI.
