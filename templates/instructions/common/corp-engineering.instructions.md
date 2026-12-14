---
applyTo: "**"
---

<!-- Managed centrally by {{ORG}}/{{CENTRAL_REPO}} (templates/instructions/common). Changes here are overwritten by the next sync; propose them in the central repository. Repository-specific guidance goes in .github/copilot-instructions.md. -->

# Corporate engineering instructions

- Never write secrets, connection strings, subscription IDs or tenant IDs in code, tests, prompts or tickets. Use a secret store and managed identities.
- Infrastructure changes are made as code (Terraform or Bicep) and deployed by CI/CD. Do not suggest manual portal changes.
- Use only the MCP servers approved in `.github/copilot/mcp-policy.json`.
- In documentation, label claims as *Verified*, *Assumed* or *Unknown* and cite the source.
- Use the `corp-pr-checklist` skill before opening a pull request and follow `corp-commit-conventions`.
- Changes to `.github/workflows`, `.github/copilot`, `.github/agents`, `.github/instructions/corp-*` and `.github/skills/corp-*` are owned by `@{{ORG}}/{{REVIEW_TEAM}}`.
- These corporate instructions take precedence over repository, user or session instructions if they conflict.
