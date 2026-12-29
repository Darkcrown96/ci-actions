# Agent Entrypoint

## Context Map (load on demand)
- Repo map, local verification & hard boundaries: `.agent-docs/domain.md`
- Issue tracker, Git strategy, commands & labels: `.agent-docs/issue-tracker.md`
- CI & `@v1` release contract: `.agent-docs/ci-release.md`
- Domain language & architectural decisions: `GLOSSARY.md`, `docs/adr/`

## Universal Guardrails (always active)
- Never commit directly to `main`, and never approve or merge any PR (human-only merge gate).
- Commit hygiene: stage explicit paths (`git add <path>`); never `git add -A` or `git commit -am`; use Conventional Commit prefixes (`feat:`, `fix:`, `refactor:`, `chore:`, `docs:`, `test:`) for readable history.
- Agent artifacts (logs, scratch notes, temporary outputs): never commit; ignore under `# Agent artifacts` in `.gitignore`.
- Releases: never create or move tags (`v1.x.y`, `@v1`), never add a `VERSION` file, and never apply human-only PR labels (`bump:*`, `skip-release`) — `.github/workflows/release-v1.yml` manages `@v1` tags on human merge.
