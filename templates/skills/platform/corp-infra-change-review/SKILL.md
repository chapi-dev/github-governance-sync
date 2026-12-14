---
name: corp-infra-change-review
description: Review IaC, Helm and networking changes in platform repositories against corporate guardrails. Use before opening a pull request that changes infrastructure.
---

# Infrastructure change review (platform domain)

Review the diff and report as a table (resource, rule, status, evidence):

| Rule | Expected |
|---|---|
| Region | Approved regions only |
| Network | Private endpoints; public network access disabled |
| Identity | Managed identity; no keys, SAS tokens or passwords |
| Secrets | Secret store references only |
| Tags | `domain`, `data-classification`, `owner`, `cost-center` |
| Logging | Diagnostic settings to the central log workspace |
| Kubernetes | Resource requests/limits, no privileged containers, images from the approved registry |
| Blast radius | No destroy/replace of stateful resources without an explicit plan note |

Use the Azure and Kubernetes MCP servers (read-only) only to read current state. Never apply changes; deployment runs in CI/CD.
