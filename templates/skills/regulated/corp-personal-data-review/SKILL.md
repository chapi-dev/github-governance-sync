---
name: corp-personal-data-review
description: Review changes in regulated repositories for personal data handling (GDPR, minimization, residency, retention). Use before opening a pull request that touches data models, adapters, prompts, logging or tests.
---

# Personal data review (regulated domain)

Review the diff and report each item as pass / fail / not applicable with file references:

1. **Minimization**: only fields required by the use case are read from source systems.
2. **Test data**: fixtures and examples are synthetic.
3. **Logging and telemetry**: no personal data in logs, traces, prompts or error messages.
4. **Authorization**: access is evaluated per end user.
5. **Residency**: storage and model endpoints are in the approved region.
6. **Legal basis**: the feature is covered by a documented legal basis or agreement (link it).
7. **Retention and deletion**: stored entities have a deletion path.

Output a Markdown table to paste in the pull request. If any item fails, propose the fix and state that Data Protection review is required.
