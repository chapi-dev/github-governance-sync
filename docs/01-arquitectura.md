# 1. Arquitectura y decisiones

## Componentes

| Componente | Función | Por qué |
|---|---|---|
| **Repo central** (`governance-sync`) | Fuente de verdad: plantillas, configuración, script y workflow reutilizable de CI | Un único sitio donde proponer y revisar cambios |
| **GitHub App** | Identidad que escribe en los repos | Token de instalación de corta duración (1 h), permisos mínimos y auditables. No depende de una persona (a diferencia de un PAT) |
| **`actions/create-github-app-token`** | Genera el token de instalación dentro del workflow | Acción oficial; evita gestionar tokens a mano |
| **CODEOWNERS** | Asigna al equipo `security` como revisor de los ficheros gobernados | La revisión la hace un equipo humano, nunca la App |
| **Ruleset "Require code owner review"** | Exige aprobación de code owners en la rama por defecto | Sin aprobación de Seguridad no hay merge |
| **Ruleset "Protect CI/CD and Copilot configuration"** (push) | Bloquea pushes a `.github/workflows/**`, `CODEOWNERS`, `.github/copilot/**`, `corp-*`, `mcp.json`… | Solo la App (bypass) y los owners pueden escribirlos; todo cambio entra por PR |
| **Ruleset "Block credential files"** (push) | Bloquea `*.pem`, `*.key`, `*.tfstate`, `*.env`… | Guardarraíl de secretos a nivel organización |
| **Ruleset "Require MCP guardrail"** | Exige el check `CI / MCP guardrail` en repos con `governance-domain` | La política MCP se valida antes de fusionar |
| **Custom property `governance-domain`** | Clasifica cada repo (`regulated`, `platform`, `governance`) | Decide qué política, instrucciones y skills recibe y a qué rulesets aplica |
| **Auto-merge** | Fusiona en cuanto se cumplen aprobaciones y checks | El flujo es automático salvo la aprobación |

## Flujo de un cambio

1. Alguien propone un cambio en `templates/` o `config/` del repo central (PR normal, revisado).
2. Al fusionarse en `main`, se lanza **Sync governance files** (también a diario en días laborables a las 06:17 UTC, y manualmente).
3. Para cada repo, el script:
   1. resuelve el dominio (`config.domains` → custom property → `defaultDomain`);
   2. expande la lista de ficheros (`{domain}` y directorios) y renderiza `{{ORG}}`, `{{CENTRAL_REPO}}` y `{{REVIEW_TEAM}}`;
   3. compara con la rama por defecto (`sync` = debe ser idéntico; `create-if-missing` = solo si no existe);
   4. calcula borrados: ficheros bajo los prefijos `prune` que ya no se distribuyen;
   5. si hay diferencias, crea **un commit** sobre la rama por defecto, actualiza la rama `governance/sync` y abre o actualiza el PR;
   6. pide revisión al equipo y activa auto-merge.
4. Seguridad aprueba → checks en verde → auto-merge.

## Decisiones

| Decisión | Alternativa descartada | Motivo |
|---|---|---|
| PR + aprobación humana | Push directo con la App | Trazabilidad y control de cambios en CI/CD |
| GitHub App | PAT de una cuenta de servicio | Tokens efímeros, permisos granulares, sin licencia extra |
| API de Git (trees/commits) | `git clone` + `git push` | Más rápido, sin credenciales en disco, un solo commit con varios ficheros y borrados |
| Workflow reutilizable + caller fino | Copiar el CI completo en cada repo | La lógica cambia en un sitio; el caller casi nunca cambia |
| Custom property de dominio | Lista manual por repo | Los rulesets pueden apuntar a la propiedad; los repos nuevos se clasifican al crearse |
| No re-pushear si el PR ya está al día | Forzar siempre | Un push nuevo descarta aprobaciones (`dismiss_stale_reviews_on_push`) |

## Límites conocidos

- Los **owners de la organización** tienen bypass en los rulesets: para probar los bloqueos usa un usuario que no sea owner.
- Si el PR de sincronización cambia **después** de aprobarlo, la aprobación se descarta y hay que volver a aprobar.
- El check `CI / MCP guardrail` valida ficheros del repo (`.vscode/mcp.json`, `.mcp.json`, `.github/agents/*.md`). La configuración personal de MCP de cada desarrollador se controla con las políticas de Copilot de la organización o enterprise, no con este repo.
- Las instrucciones de Copilot orientan al modelo, pero no son un control de seguridad. Los controles reales son los rulesets, CODEOWNERS, el CI y las políticas de Copilot.
