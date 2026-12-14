---
applyTo: "**"
---

<!-- Managed centrally by {{ORG}}/{{CENTRAL_REPO}} (templates/instructions/regulated). Changes here are overwritten by the next sync. -->

# Regulated domain instructions (personal data)

This repository processes **personal data** (for example, employee or customer records).

- Treat every personal attribute (name, ID number, e-mail, manager, history, free-text notes) as personal data under GDPR.
- Use synthetic data in examples, tests, fixtures and prompts. Never copy real records.
- Do not log personal data or include it in traces, telemetry or error messages.
- Authorize per end user; never with a shared technical identity.
- Do not suggest features that monitor or evaluate individuals without an approved legal basis.
- New data sources or fields need Data Protection review: run the `corp-personal-data-review` skill and link the result in the pull request.
- Approved MCP servers in this repository: Atlassian (Jira/Confluence) and Outlook Mail only.
