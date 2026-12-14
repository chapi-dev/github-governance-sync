# 2. Paso a paso para replicarlo

## Requisitos

- Una **organización** de GitHub y ser **owner**. Push rulesets, custom properties y rulesets de organización en repos privados requieren GitHub Team o Enterprise Cloud.
- GitHub Actions habilitado en la organización, permitiendo las acciones `actions/*`.
- En local: [GitHub CLI](https://cli.github.com/) (`gh auth login` con scopes `admin:org` y `repo`), `jq` y `bash`.

## 1. Repositorio central

1. En esta página pulsa **Use this template → Create a new repository**.
2. Owner: tu organización. Nombre recomendado: **`governance-sync`** (otro nombre funciona: pásalo como `CENTRAL_REPO` al script de setup).
3. Visibilidad: privado o interno. El script de setup lo comparte con la organización para que los repos puedan usar su workflow reutilizable.
4. Clónalo y edita `config/repos.json`:

| Clave | Significado |
|---|---|
| `branch` | Rama de los PRs de sincronización |
| `reviewTeam` | Slug del equipo revisor (CODEOWNERS) |
| `mergeMethod` | `SQUASH`, `MERGE` o `REBASE` para auto-merge |
| `files[]` | `source` (fichero o directorio, admite `{domain}`), `target`, `mode` (`sync` o `create-if-missing`) |
| `prune[]` | Prefijos gestionados: lo que haya bajo ellos y no esté en `templates/` se borra |
| `domains` | Dominio por repo. Si falta, se usa la custom property y después `defaultDomain` |
| `repositories` | Repos gestionados. **Si eliminas la clave**, se gestionan todos los repos de la instalación de la App |

## 2. GitHub App

**Organization settings → Developer settings → GitHub Apps → New GitHub App**

| Campo | Valor |
|---|---|
| Name | `<org> Governance Sync` |
| Homepage URL | URL del repo central |
| Webhook | Desmarca **Active** (no se usa) |
| Where can this GitHub App be installed? | **Only on this account** |

Permisos:

| Ámbito | Permiso | Acceso | Para qué |
|---|---|---|---|
| Repository | Contents | Read and write | Crear rama, árbol y commit |
| Repository | Pull requests | Read and write | Abrir/actualizar PRs, pedir revisión, auto-merge |
| Repository | **Workflows** | Read and write | **Imprescindible** para escribir en `.github/workflows/` |
| Repository | Metadata | Read-only | Obligatorio |
| Repository | Custom properties | Read-only | Opcional: leer `governance-domain` |
| Organization | Members | Read-only | Pedir revisión a un equipo |

Después:

1. **Create GitHub App** → anota el **App ID** y el **Client ID**.
2. **Generate a private key** → descarga el `.pem`. Guárdalo fuera del repo y bórralo cuando lo hayas subido como secreto.
3. **Install App** → tu organización → *All repositories* (o *Only select repositories* incluyendo los gestionados).

## 3. Configurar la organización

Desde la raíz del repo central:

```bash
ORG=mi-org \
APP_ID=1234567 \
APP_CLIENT_ID=Iv23liXXXXXXXXXXXXXX \
APP_PRIVATE_KEY_FILE=~/Downloads/governance-sync.private-key.pem \
CENTRAL_REPO=governance-sync \
./setup/bootstrap-org.sh
```

El script es idempotente y hace:

| Qué | Cómo |
|---|---|
| Equipo `security` | Lo crea si no existe |
| Custom property `governance-domain` | `single_select`: `regulated`, `platform`, `governance` |
| Repo central | Comparte los workflows reutilizables con la org, marca `governance`, crea `SYNC_APP_CLIENT_ID` (variable) y `SYNC_APP_PRIVATE_KEY` (secreto) |
| Cada repo de `repositories` | `Allow auto-merge`, borrar rama al fusionar, `security` con `write`, valor de `governance-domain` |
| Rulesets | Crea o actualiza los de `setup/rulesets/`, con la App como bypass del push ruleset |

Añade los miembros de Seguridad: **Organization → Teams → security → Add member**.

> [!IMPORTANT]
> Los push rulesets solo aceptan `bypass_mode: always`; `pull_request` devuelve HTTP 422.

## 4. Revisar la configuración

| Dónde | Qué comprobar |
|---|---|
| Organization settings → Rules → Rulesets | 4 rulesets activos; la App aparece en el bypass de *Protect CI/CD and Copilot configuration* |
| Organization settings → Custom properties | `governance-domain` y sus valores por repo |
| Repo central → Settings → Secrets and variables → Actions | `SYNC_APP_CLIENT_ID` y `SYNC_APP_PRIVATE_KEY` |
| Repo central → Settings → Actions → General → Access | *Accessible from repositories in the organization* |

## 5. Primera sincronización

1. **Actions → Sync governance files → Run workflow** con `dry_run` marcado. El resumen del run muestra una tabla con el dominio y los ficheros con drift de cada repo.
2. Si es lo esperado, vuelve a lanzarlo sin `dry_run`. En cada repo aparecerá un PR `chore: sync centrally managed CI and Copilot governance files` con la revisión de `security` pedida y auto-merge activo.

Para probar en local sin abrir PRs:

```bash
GH_TOKEN=$(gh auth token) ORG=mi-org CENTRAL_REPO=governance-sync DRY_RUN=true ./scripts/sync-governance.sh
```

## 6. Aprobar y fusionar

Como miembro de `security`, abre el PR → **Files changed** → **Review changes** → **Approve**. Con los checks en verde, el auto-merge lo fusiona.

Aprobación en lote, después de revisar los diffs (`gh pr diff`):

```bash
for repo in $(jq -r '.repositories[]' config/repos.json); do
  pr=$(gh pr list -R "mi-org/$repo" --head governance/sync --json number --jq '.[0].number')
  [ -n "$pr" ] && gh pr review "$pr" -R "mi-org/$repo" --approve -b "Approved by Security"
done
```

## 7. Operación diaria

| Quiero… | Hago… |
|---|---|
| Cambiar el CI de todos los repos | PR en `.github/workflows/reusable-ci.yml` del repo central. Los repos lo usan en la siguiente ejecución, sin PRs |
| Cambiar el caller, CODEOWNERS, política MCP, instrucciones o skills | PR en `templates/`; al fusionarse se abren PRs en los repos |
| Añadir un repo | Añádelo a `repositories` (y a `domains`), vuelve a ejecutar `bootstrap-org.sh` con `SKIP_RULESETS=true` |
| Retirar una skill corporativa | Borra `templates/skills/<dominio>/corp-…/`; el *prune* la borra en los repos |
| Añadir un dominio | Crea `templates/copilot/*.{dominio}.json`, `templates/instructions/{dominio}/` y `templates/skills/{dominio}/`, añade el valor a la custom property y al ruleset *Require MCP guardrail* |
