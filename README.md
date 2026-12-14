# github-governance-sync

Patrón para **mantener sincronizados el CI y la configuración de GitHub Copilot** en todos los repositorios de una organización desde un repositorio central. Usa una **GitHub App**, **pull requests revisados por el equipo de Seguridad (CODEOWNERS)**, **auto-merge** y **rulesets de organización**.

> [!NOTE]
> Esta solución combina piezas oficiales de Github(GitHub Apps, `actions/create-github-app-token`, CODEOWNERS, rulesets, custom properties y auto-merge) y sirve como base para una implementación adaptada a cada organización pero no es un producto por si mismo.

## Qué resuelve

- Un único **caller de CI** (`.github/workflows/ci.yml`) en todos los repos, que llama a un workflow reutilizable central.
- **Instrucciones y skills corporativas de Copilot** (`corp-*`) como base común en cada repo; cada equipo y cada sesión añaden lo suyo encima.
- **Política de MCP servers** por dominio (por ejemplo, `regulated` con datos personales y `platform`), validada en CI (`CI / MCP guardrail`).
- **Nadie cambia estos ficheros directamente**: un push ruleset los protege y solo la App (y los owners) pueden escribirlos; los cambios llegan por PR y los aprueba Seguridad.

## Cómo funciona

```mermaid
sequenceDiagram
    autonumber
    participant Dev as Equipo de gobierno
    participant Central as Repo central (este repo)
    participant WF as Workflow "Sync governance files"
    participant App as GitHub App
    participant Repo as Repos de la organización
    participant Sec as Equipo Security

    Note over Repo,Sec: Rulesets: solo la App (bypass) puede escribir en .github/workflows,<br/>CODEOWNERS y ficheros Copilot.<br/>Merge requiere code owner + check "CI / MCP guardrail"
    Dev->>Central: PR que cambia templates/ o config/
    Central->>WF: push a main (templates/, config/, scripts/) / cron L-V 06:17 UTC / manual
    WF->>App: actions/create-github-app-token
    App-->>WF: token de instalación (1 h)
    loop por cada repositorio
        WF->>Repo: compara templates renderizadas con la rama por defecto
        alt hay diferencias y no hay PR abierto
            WF->>Repo: rama governance/sync + 1 commit + PR
            WF->>Sec: solicita revisión (CODEOWNERS la pide también automáticamente)
            WF->>Repo: activa auto-merge
        else PR abierto con contenido distinto
            WF->>Repo: actualiza la rama governance/sync (Security debe volver a aprobar)
        else PR abierto ya al día
            Note over WF,Repo: no se toca (se conservan las aprobaciones)
        end
    end
    Sec->>Repo: aprueba el PR (la App nunca aprueba)
    Repo->>Repo: rulesets OK (code owner + checks) → auto-merge
```

Principios:

1. **La App nunca aprueba sus propios PRs.** La aprobación la hace el equipo de Seguridad mediante CODEOWNERS.
2. **Un commit por sincronización**, construido con la API de Git (trees/commits), sin clonar repos.
3. **Idempotente**: si el PR abierto ya contiene lo correcto, no hace push (conserva aprobaciones); si un repo vuelve a estar alineado, cierra el PR obsoleto.
4. **Plantillas independientes de la organización**: `{{ORG}}`, `{{CENTRAL_REPO}}` y `{{REVIEW_TEAM}}` se sustituyen al sincronizar.

## Inicio rápido

| Paso | Qué hacer | Detalle |
|---|---|---|
| 1 | Crear el repo central desde esta plantilla (**Use this template**) en tu organización, con el nombre `governance-sync` | [docs/02-paso-a-paso.md](docs/02-paso-a-paso.md#1-repositorio-central) |
| 2 | Crear la GitHub App e instalarla | [docs/02-paso-a-paso.md](docs/02-paso-a-paso.md#2-github-app) |
| 3 | (Opcional) Crear los repos de ejemplo: `ORG=mi-org ./setup/create-example-repos.sh` | [docs/04-escenarios.md](docs/04-escenarios.md) |
| 4 | Configurar la organización: `ORG=mi-org APP_ID=123 APP_CLIENT_ID=Iv23… APP_PRIVATE_KEY_FILE=app.pem ./setup/bootstrap-org.sh` | [docs/02-paso-a-paso.md](docs/02-paso-a-paso.md#3-configurar-la-organización) |
| 5 | Lanzar **Actions → Sync governance files** primero con `dry_run`, luego sin él | [docs/02-paso-a-paso.md](docs/02-paso-a-paso.md#5-primera-sincronización) |
| 6 | Aprobar los PRs como miembro de `security` → auto-merge | [docs/02-paso-a-paso.md](docs/02-paso-a-paso.md#6-aprobar-y-fusionar) |

## Estructura

| Ruta | Descripción |
|---|---|
| `scripts/sync-governance.sh` | Lógica de sincronización (`gh` + `jq`). |
| `.github/workflows/sync-governance.yml` | Workflow que genera el token de la App y ejecuta la sincronización. |
| `.github/workflows/reusable-ci.yml` | Workflow reutilizable: `MCP guardrail` + `Build and test`. |
| `.github/workflows/validate.yml` | Valida este repositorio (actionlint, shellcheck, JSON). |
| `config/repos.json` | Ficheros gestionados, repos, dominios, equipo revisor, prefijos de limpieza. |
| `templates/` | Lo que se distribuye: `ci.yml`, `CODEOWNERS`, política MCP y settings por dominio, instrucciones y skills `corp-*`, esqueleto de `copilot-instructions.md`. |
| `policy/mcp-catalog.json` | Catálogo de MCP servers aprobados, por packs. |
| `setup/bootstrap-org.sh` | Configura equipo, custom property, permisos, auto-merge, rulesets y credenciales de la App. |
| `setup/rulesets/*.json` | Rulesets de organización. |
| `setup/create-example-repos.sh` | Crea `sample-service` (platform) y `sample-hr-api` (regulated). |
| `examples/` | Contenido de los repos de ejemplo y un `mcp.json` que viola la política. |

## Documentación

1. [Arquitectura y decisiones](docs/01-arquitectura.md)
2. [Paso a paso para replicarlo](docs/02-paso-a-paso.md)
3. [Copilot: instrucciones, skills y MCP por capas](docs/03-copilot.md)
4. [Escenarios de prueba de principio a fin](docs/04-escenarios.md)
5. [Problemas frecuentes](docs/05-troubleshooting.md)

## Licencia

[MIT](LICENSE)
