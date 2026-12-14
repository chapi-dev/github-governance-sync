---
applyTo: "**"
---

<!-- Managed centrally by {{ORG}}/{{CENTRAL_REPO}} (templates/instructions/platform). Changes here are overwritten by the next sync. -->

# Platform domain instructions

- Shared platform components must stay domain-agnostic: no business-specific logic or personal data.
- Cloud resources: private endpoints, public network access disabled, managed identity, diagnostic settings to the central log workspace, and tags `domain`, `data-classification`, `owner`, `cost-center`.
- Kubernetes: changes through Helm values or IaC; read-only cluster access from Copilot.
- Run the `corp-infra-change-review` skill for any change to IaC, Helm or networking.
- Approved MCP packs in this repository: baseline (Jira/Confluence), Azure, Kubernetes (read-only) and Google Workspace (no personal data).
