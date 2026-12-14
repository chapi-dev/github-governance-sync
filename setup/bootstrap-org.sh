#!/usr/bin/env bash
# Configures an organization for the governance sync. Idempotent: safe to run again.
#
#   ORG=my-org APP_ID=123456 ./setup/bootstrap-org.sh
#
# Required: ORG, APP_ID (GitHub App ID, used as ruleset bypass actor).
# Optional: CENTRAL_REPO (default: governance-sync), APP_CLIENT_ID and APP_PRIVATE_KEY_FILE to
# store the App credentials in the central repository, SKIP_RULESETS=true.
# Run it as an organization owner with `gh auth login` (scopes: admin:org, repo).
set -euo pipefail

: "${ORG:?ORG is required}"
: "${APP_ID:?APP_ID is required}"
CENTRAL_REPO="${CENTRAL_REPO:-governance-sync}"
CONFIG="${CONFIG:-config/repos.json}"
REVIEW_TEAM="$(jq -r '.reviewTeam' "$CONFIG")"
DOMAIN_PROPERTY="$(jq -r '.domainProperty // "governance-domain"' "$CONFIG")"

step() { echo; echo "==> $*"; }

step "Review team @$ORG/$REVIEW_TEAM"
if ! gh api "orgs/$ORG/teams/$REVIEW_TEAM" > /dev/null 2>&1; then
  gh api -X POST "orgs/$ORG/teams" -f name="$REVIEW_TEAM" -f privacy=closed \
    -f description="Approves changes to CI/CD and Copilot governance files" > /dev/null
  echo "created"
else
  echo "already exists"
fi

step "Custom property '$DOMAIN_PROPERTY'"
gh api -X PUT "orgs/$ORG/properties/schema/$DOMAIN_PROPERTY" --input - > /dev/null <<EOF
{
  "value_type": "single_select",
  "required": false,
  "description": "Governance domain: selects the Copilot policy, instructions and skills synced to the repository",
  "allowed_values": ["regulated", "platform", "governance"],
  "values_editable_by": "org_actors"
}
EOF
echo "ok"

step "Central repository $ORG/$CENTRAL_REPO"
# Private/internal repositories must share their reusable workflows with the organization.
visibility="$(gh api "repos/$ORG/$CENTRAL_REPO" --jq '.visibility')"
if [[ "$visibility" != "public" ]]; then
  gh api -X PUT "repos/$ORG/$CENTRAL_REPO/actions/permissions/access" -f access_level=organization > /dev/null
  echo "reusable workflows shared with the organization"
fi
gh api -X PATCH "orgs/$ORG/properties/values" --input - > /dev/null <<EOF
{"repository_names": ["$CENTRAL_REPO"], "properties": [{"property_name": "$DOMAIN_PROPERTY", "value": "governance"}]}
EOF
if [[ -n "${APP_CLIENT_ID:-}" ]]; then
  gh variable set SYNC_APP_CLIENT_ID -R "$ORG/$CENTRAL_REPO" --body "$APP_CLIENT_ID"
fi
if [[ -n "${APP_PRIVATE_KEY_FILE:-}" ]]; then
  gh secret set SYNC_APP_PRIVATE_KEY -R "$ORG/$CENTRAL_REPO" < "$APP_PRIVATE_KEY_FILE"
fi

step "Governed repositories"
while IFS= read -r repo; do
  domain="$(jq -r --arg r "$repo" '.domains[$r] // .defaultDomain' "$CONFIG")"
  gh api -X PATCH "repos/$ORG/$repo" -F allow_auto_merge=true -F delete_branch_on_merge=true > /dev/null
  gh api -X PUT "orgs/$ORG/teams/$REVIEW_TEAM/repos/$ORG/$repo" -f permission=push > /dev/null
  gh api -X PATCH "orgs/$ORG/properties/values" --input - > /dev/null <<EOF
{"repository_names": ["$repo"], "properties": [{"property_name": "$DOMAIN_PROPERTY", "value": "$domain"}]}
EOF
  echo "$repo: auto-merge on, @$ORG/$REVIEW_TEAM write, $DOMAIN_PROPERTY=$domain"
done < <(jq -r '.repositories[]?' "$CONFIG")

if [[ "${SKIP_RULESETS:-false}" == "true" ]]; then
  exit 0
fi

step "Organization rulesets"
for file in setup/rulesets/*.json; do
  body="$(jq --arg repo "$CENTRAL_REPO" --argjson app "$APP_ID" --arg prop "$DOMAIN_PROPERTY" '
    walk(if . == "__CENTRAL_REPO__" then $repo elif . == "__APP_ID__" then $app else . end)
    | (.conditions.repository_property.include[]?.name) |= $prop' "$file")"
  name="$(jq -r '.name' <<< "$body")"
  id="$(gh api "orgs/$ORG/rulesets" --paginate --jq ".[] | select(.name == \"$name\") | .id")"
  if [[ -n "$id" ]]; then
    gh api -X PUT "orgs/$ORG/rulesets/$id" --input - > /dev/null <<< "$body"
    echo "updated: $name ($id)"
  else
    id="$(gh api -X POST "orgs/$ORG/rulesets" --input - --jq '.id' <<< "$body")"
    echo "created: $name ($id)"
  fi
done

echo
echo "Done. Add the members of @$ORG/$REVIEW_TEAM and run the 'Sync governance files' workflow."
