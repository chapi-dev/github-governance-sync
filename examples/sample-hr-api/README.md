# sample-hr-api

Sample **regulated** repository (personal data) governed by the central governance sync.

- Domain: `regulated` (custom property `governance-domain`).
- All data in this repository is synthetic.
- `.vscode/mcp.json` declares only the approved Atlassian MCP server; the `CI / MCP guardrail` check validates it.

```bash
python -m unittest discover -v
```
