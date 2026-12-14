# 4. Escenarios de prueba de principio a fin

Usan los repos de ejemplo:

```bash
ORG=mi-org ./setup/create-example-repos.sh   # sample-service (platform) y sample-hr-api (regulated)
ORG=mi-org APP_ID=... ./setup/bootstrap-org.sh
```

Para los escenarios de bloqueo necesitas un usuario **que no sea owner** de la organización (los owners tienen bypass), con `write` en los repos de ejemplo.

## Escenario 1: primera sincronización

1. **Actions → Sync governance files → Run workflow** (sin `dry_run`).
2. Resultado esperado en el resumen del run:

| Repo | Dominio | Ficheros |
|---|---|---|
| `sample-hr-api` | regulated | `ci.yml`, `CODEOWNERS`, `mcp-policy.json`, `settings.json`, `corp-engineering`, `corp-regulated`, `copilot-instructions.md`, `corp-commit-conventions`, `corp-pr-checklist`, `corp-personal-data-review` |
| `sample-service` | platform | Igual, pero con `corp-platform` y `corp-infra-change-review` |

3. En cada PR: revisión pedida a `security`, auto-merge activo y checks `CI / MCP guardrail` y `CI / Build and test` en verde.
4. Aprueba como `security` y el PR se fusiona solo.

## Escenario 2: cambiar la base corporativa

1. En el repo central, edita `templates/instructions/common/corp-engineering.instructions.md` y fusiona el cambio en `main`.
2. El workflow se lanza solo y abre un PR en cada repo **solo con ese fichero**.

## Escenario 3: el equipo personaliza su repo

1. Como desarrollador del equipo, edita `.github/copilot-instructions.md` en `sample-service` y añade una skill `.github/skills/team-release-notes/SKILL.md`. El PR necesita la aprobación de alguien del equipo, **no** de `security`, porque esos ficheros no tienen code owner.
2. Lanza la sincronización: **no** hay PR nuevo (`create-if-missing` y skill sin prefijo `corp-`).

## Escenario 4: intento de saltarse la gobernanza

1. Como usuario no owner, intenta hacer push directo a `main` (o a cualquier rama) modificando `.github/workflows/ci.yml` o `.github/skills/corp-pr-checklist/SKILL.md`.
2. Esperado: `push declined due to repository rule violations` (*Protect CI/CD and Copilot configuration*).
3. Si un owner lo cambia con bypass, la siguiente sincronización (cron o manual) abre un PR que lo **revierte**.

## Escenario 5: MCP no aprobado

Hay dos barreras:

- Un usuario no owner **ni siquiera puede hacer push** de `.vscode/mcp.json`, porque lo bloquea el push ruleset.
- Para ver la segunda barrera, el check, hazlo como owner (bypass).

1. En una rama de `sample-hr-api`, copia `examples/violations/.vscode/mcp.json` a `.vscode/mcp.json` y abre un PR.
2. Esperado en `CI / MCP guardrail`:
   - `MCP server 'azure' is not approved for the 'regulated' domain` (Azure solo está aprobado en `platform`);
   - `MCP server 'tunnel-tools' is not approved…`.
3. El ruleset *Require MCP guardrail* impide fusionar.

## Escenario 6: retirar una skill

1. Borra `templates/skills/platform/corp-infra-change-review/` en el repo central y fusiona.
2. Esperado: PR en `sample-service` que **borra** `.github/skills/corp-infra-change-review/SKILL.md` (aparece como `-…` en el resumen del run).

## Escenario 7: fichero de credenciales

1. Intenta hacer push de un fichero `deploy.pem` o `.env` a cualquier repo.
2. Esperado: rechazado por *Block credential files*.
