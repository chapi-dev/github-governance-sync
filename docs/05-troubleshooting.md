# 5. Problemas frecuentes

| Síntoma | Causa | Solución |
|---|---|---|
| El job *Sync governance files* aparece como *skipped* | Falta la variable `SYNC_APP_CLIENT_ID` | Créala en el repo central (lo hace `bootstrap-org.sh` con `APP_CLIENT_ID`) |
| `refusing to allow a GitHub App to create or update workflow … without workflows permission` | La App no tiene **Workflows: write** | Añade el permiso y **acepta la actualización de permisos** en la instalación (Organization settings → GitHub Apps → Configure) |
| `push declined due to repository rule violations` en la App | La App no está en el bypass del push ruleset | Vuelve a ejecutar `bootstrap-org.sh` con el `APP_ID` correcto |
| HTTP 422 al crear el push ruleset con `bypass_mode: pull_request` | No admitido en push rulesets | Usa `always` |
| `could not request review from team 'security'` | El equipo no tiene acceso al repo o la App no tiene *Members: read* | `security` con `write` en el repo; revisa permisos de la App |
| `could not enable auto-merge` | `Allow auto-merge` deshabilitado o el PR ya puede fusionarse | Habilítalo (`bootstrap-org.sh`); si no hay checks ni revisiones requeridas, GitHub no admite auto-merge |
| El caller falla con `workflow was not found` o `not allowed to use` | El repo central es privado y no comparte sus workflows | Repo central → Settings → Actions → Access → *Accessible from repositories in the organization* |
| El PR no se fusiona tras aprobar | Falta un check requerido o la aprobación se descartó por un push posterior | Revisa los checks; vuelve a aprobar |
| Se aprobó y el PR volvió a pedir revisión | La plantilla cambió y la sincronización actualizó el PR | Comportamiento esperado (`dismiss_stale_reviews_on_push`) |
| Drift falso en Windows con `DRY_RUN` local | Fin de línea CRLF en las plantillas o `jq.exe` que añade `\r` | El repo fuerza LF (`.gitattributes`); en Windows usa WSL o Git Bash con `jq --binary` |
| Como owner puedo hacer push a `.github/workflows` | Los owners tienen bypass | Prueba con un usuario no owner |
| Un repo nuevo no recibe nada | No está en `repositories` o la App no está instalada en él | Añádelo a la config o elimina la clave `repositories` para gestionar todos los repos de la instalación |
