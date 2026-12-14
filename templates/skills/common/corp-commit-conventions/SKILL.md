---
name: corp-commit-conventions
description: Write commit messages and pull request titles following the corporate Conventional Commits rules. Use when committing changes or naming a pull request.
---

# Commit conventions

Format: `<type>(<scope>): <summary>`

| Type | Use for |
|---|---|
| `feat` | New functionality |
| `fix` | Bug fix |
| `chore` | Maintenance, dependencies, synced governance files |
| `ci` | Pipelines and workflows |
| `docs` | Documentation only |
| `refactor` | Code change without behaviour change |
| `test` | Tests only |

Rules:

- Summary in English, imperative mood, at most 72 characters, no trailing period.
- Scope is the component (for example `api`, `billing`, `terraform`).
- Reference the work item in the body: `Refs: PROJ-123`.
- One logical change per commit. Never include secrets or personal data in messages.
