# 3. Copilot: instrucciones, skills y MCP por capas

## Capas

| Capa | Ficheros | Quién la cambia | Cómo se actualiza |
|---|---|---|---|
| **1. Base corporativa** | `.github/instructions/corp-*.instructions.md`, `.github/skills/corp-*/SKILL.md`, `.github/copilot/mcp-policy.json`, `.github/copilot/settings.json` | Equipo de gobierno + Seguridad | PR en el repo central → PRs automáticos en los repos → aprobación de `security` |
| **2. Repositorio** | `.github/copilot-instructions.md`, otras instrucciones y skills sin prefijo `corp-` | Equipo del repo | PR normal en su repo. `copilot-instructions.md` se crea una vez (`create-if-missing`) y no se vuelve a tocar |
| **3. Usuario / sesión** | Instrucciones personales, prompts, contexto de la sesión | Cada desarrollador | Se añaden a lo anterior; no modifican los ficheros del repo |

Así la base es común y versionada, y cada equipo y sesión la amplía sin perderla.

## Reglas

- Los ficheros `corp-*` se **sobrescriben** en cada sincronización. Los cambios se proponen en el repo central.
- **Prune**: si una instrucción o skill `corp-*` desaparece de `templates/`, la siguiente sincronización la borra. Lo que no empieza por `corp-` nunca se toca.
- **CODEOWNERS** separa la propiedad: `security` es owner de `corp-*`, workflows, `.github/copilot/`, agents, hooks y `mcp.json`. `copilot-instructions.md` y el resto de skills son del equipo.
- El push ruleset impide escribir directamente en `corp-*`, aunque tengas permiso `write` en el repo.
- Todas las capas se envían al modelo. GitHub documenta la precedencia *personal > repositorio > organización* en caso de conflicto. La frase "corporate instructions take precedence" de `corp-engineering` es una indicación al modelo, **no un control**. Los controles son los rulesets, CODEOWNERS, el CI y las políticas de Copilot.

## Instrucciones por dominio

| Dominio | Instrucciones | Skills |
|---|---|---|
| todos | `corp-engineering` | `corp-pr-checklist`, `corp-commit-conventions` |
| `regulated` | `corp-regulated` (GDPR, datos sintéticos, sin datos personales en logs) | `corp-personal-data-review` |
| `platform` | `corp-platform` (red privada, identidades gestionadas, tags, Kubernetes solo lectura) | `corp-infra-change-review` |

Las instrucciones usan `applyTo: "**"` en el front matter. Las skills siguen el formato `skills/<nombre>/SKILL.md` con `name` y `description`.

## Política de MCP servers

`policy/mcp-catalog.json` agrupa los servidores aprobados en **packs**:

| Pack | Servidores | `regulated` | `platform` |
|---|---|---|---|
| `baseline` | Atlassian (Jira + Confluence) | ✅ | ✅ |
| `mail` | Outlook Mail (Microsoft 365) | ✅ | |
| `azure` | Azure MCP (solo lectura), Azure DevOps, Microsoft Learn | | ✅ |
| `kubernetes` | AKS-MCP y kubernetes-mcp-server (solo lectura) | | ✅ |
| `google-workspace` | Drive y Calendar | | ✅ |

Cada repo recibe `.github/copilot/mcp-policy.json` según su dominio. El job **`CI / MCP guardrail`** del workflow reutilizable:

- valida los servidores declarados en `.vscode/mcp.json`, `.mcp.json`, `.github/mcp.json` y en el front matter `mcp-servers` de `.github/agents/**/*.md`;
- falla si un servidor no coincide con la política (URL con comodines o comando exacto);
- falla si hay credenciales literales en `headers` o `env` (hay que usar `${input:…}` o `${env:…}`);
- falla si `.github/copilot/settings.json` declara un marketplace de plugins no aprobado;
- si el repo aún no tiene política, aplica la base: solo Atlassian.

## Complementos a nivel organización o enterprise (fuera de este repo)

| Control | Dónde |
|---|---|
| Habilitar o deshabilitar MCP en Copilot, registro de MCP y acceso restringido al registro | Políticas de Copilot de la organización o enterprise |
| Custom instructions de organización | Organization settings → Copilot |
| Marketplace de plugins corporativos | Un repo `{{ORG}}/copilot-plugins` (ya admitido en `allowedMarketplaces`) |

Este repo cubre lo que vive **en los repositorios**; esas políticas cubren la configuración personal de cada usuario.
