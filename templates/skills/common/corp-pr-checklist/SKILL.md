---
name: corp-pr-checklist
description: Prepare a pull request - run checks, write the description with the corporate template and link the work item. Use before opening or updating a pull request.
---

# Pull request checklist

1. Run the repository build and tests (see `.github/copilot-instructions.md`); fix failures before continuing.
2. Confirm no secrets, credential files (`.env`, `*.pem`, `*.tfstate`) or real personal data are staged.
3. Write the pull request description with these sections:
   - **Summary**: what and why, in two or three sentences.
   - **Work item**: link to the Jira issue (use the `atlassian` MCP server to find or create it).
   - **Data classification**: `public`, `internal` or `personal-data`.
   - **Changes to governed paths**: list any file under `.github/workflows`, `.github/copilot`, `.github/agents`, `.vscode/mcp.json`; these need review from the governance team.
   - **Testing**: commands run and results.
4. Use a Conventional Commits title (see `corp-commit-conventions`).
