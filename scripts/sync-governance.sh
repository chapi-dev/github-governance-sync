#!/usr/bin/env bash
# Synchronizes centrally managed files (CI caller, CODEOWNERS, Copilot policy, instructions
# and skills) into the repositories of an organization. For each repository that differs,
# it creates/updates a branch with a single commit, opens a pull request, requests review
# from the review team (CODEOWNERS) and enables auto-merge.
#
# Required environment: GH_TOKEN (GitHub App installation token) and ORG.
# Optional: CONFIG (default config/repos.json), CENTRAL_REPO (default: name of
# $GITHUB_REPOSITORY), DRY_RUN=true to only report drift.
set -euo pipefail

CONFIG="${CONFIG:-config/repos.json}"
DRY_RUN="${DRY_RUN:-false}"
: "${ORG:?ORG is required}"
: "${GH_TOKEN:?GH_TOKEN is required}"
CENTRAL_REPO="${CENTRAL_REPO:-${GITHUB_REPOSITORY#*/}}"
: "${CENTRAL_REPO:?CENTRAL_REPO is required when GITHUB_REPOSITORY is not set}"
export ORG CENTRAL_REPO CONFIG DRY_RUN

BRANCH="$(jq -r '.branch' "$CONFIG")"
REVIEW_TEAM="$(jq -r '.reviewTeam' "$CONFIG")"
MERGE_METHOD="$(jq -r '.mergeMethod // "SQUASH"' "$CONFIG")"
TITLE="$(jq -r '.commitMessage // "chore: sync centrally managed governance files"' "$CONFIG")"
DOMAIN_PROPERTY="$(jq -r '.domainProperty // "governance-domain"' "$CONFIG")"
SUMMARY="${GITHUB_STEP_SUMMARY:-/dev/null}"

log() { echo "[$1] $2"; }

# Replaces {{ORG}}, {{CENTRAL_REPO}} and {{REVIEW_TEAM}} so templates stay organization-agnostic.
render() {
  sed -e "s|{{ORG}}|$ORG|g" -e "s|{{CENTRAL_REPO}}|$CENTRAL_REPO|g" \
    -e "s|{{REVIEW_TEAM}}|$REVIEW_TEAM|g" "$1" > "$2"
}

# Domain precedence: config "domains" map > repository custom property > "defaultDomain".
resolve_domain() {
  local repo="$1" domain
  domain="$(jq -r --arg r "$repo" '.domains[$r] // empty' "$CONFIG")"
  if [[ -z "$domain" ]]; then
    domain="$(gh api "repos/$ORG/$repo/properties/values" \
      --jq ".[] | select(.property_name == \"$DOMAIN_PROPERTY\") | .value" 2>/dev/null || true)"
  fi
  echo "${domain:-$(jq -r '.defaultDomain' "$CONFIG")}"
}

# Lists target repositories: the "repositories" array, or every non-archived repository the
# App installation can access (except the central repository) when the array is omitted.
list_repos() {
  if jq -e '.repositories' "$CONFIG" > /dev/null; then
    jq -r '.repositories[]' "$CONFIG"
  else
    gh api --paginate installation/repositories \
      --jq '.repositories[] | select(.archived | not) | .name' | grep -vx "$CENTRAL_REPO" || true
  fi
}

# Prints the managed files for <domain> as a JSON array of {source, target, mode}. Resolves
# the {domain} placeholder and expands directory sources into one entry per file.
expand_files() {
  local domain="$1" count i src target mode file out='[]'
  count="$(jq '.files | length' "$CONFIG")"
  for ((i = 0; i < count; i++)); do
    src="$(jq -r ".files[$i].source" "$CONFIG")"
    src="${src//\{domain\}/$domain}"
    target="$(jq -r ".files[$i].target" "$CONFIG")"
    mode="$(jq -r ".files[$i].mode" "$CONFIG")"
    if [[ -d "$src" ]]; then
      while IFS= read -r file; do
        out="$(jq --arg s "$file" --arg t "${target%/}/${file#"${src%/}/"}" --arg m "$mode" \
          '. + [{source: $s, target: $t, mode: $m}]' <<< "$out")"
      done < <(find "$src" -type f | LC_ALL=C sort)
    elif [[ -f "$src" ]]; then
      out="$(jq --arg s "$src" --arg t "$target" --arg m "$mode" \
        '. + [{source: $s, target: $t, mode: $m}]' <<< "$out")"
    fi
  done
  echo "$out"
}

# Writes the file at <path> in <repo>@<ref> to stdout. Returns 1 if it does not exist.
remote_file() {
  gh api -H "Accept: application/vnd.github.raw+json" \
    "repos/$ORG/$1/contents/$3?ref=$2" 2>/dev/null
}

ensure_review_and_automerge() {
  local repo="$1" number="$2" node_id="$3"

  gh api -X POST "repos/$ORG/$repo/pulls/$number/requested_reviewers" \
    -f "team_reviewers[]=$REVIEW_TEAM" > /dev/null \
    || log "$repo" "WARNING: could not request review from team '$REVIEW_TEAM'"

  # $id/$method are GraphQL variables, not shell expansions.
  # shellcheck disable=SC2016
  gh api graphql \
    -f query='mutation($id: ID!, $method: PullRequestMergeMethod!) {
      enablePullRequestAutoMerge(input: {pullRequestId: $id, mergeMethod: $method}) { clientMutationId }
    }' \
    -f id="$node_id" -f method="$MERGE_METHOD" > /dev/null \
    || log "$repo" "WARNING: could not enable auto-merge (is 'Allow auto-merge' enabled?)"
}

sync_repo() {
  local repo="$1" domain default_branch base_sha files
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT

  domain="$(resolve_domain "$repo")"
  default_branch="$(gh api "repos/$ORG/$repo" --jq '.default_branch')"
  base_sha="$(gh api "repos/$ORG/$repo/git/ref/heads/$default_branch" --jq '.object.sha')"
  files="$(expand_files "$domain")"

  # Changes are {target, source}; a null source means the file must be deleted.
  local changes='[]' n i source target mode
  n="$(jq 'length' <<< "$files")"
  for ((i = 0; i < n; i++)); do
    target="$(jq -r ".[$i].target" <<< "$files")"
    mode="$(jq -r ".[$i].mode" <<< "$files")"
    source="$tmp/src.$i"
    render "$(jq -r ".[$i].source" <<< "$files")" "$source"
    if remote_file "$repo" "$default_branch" "$target" > "$tmp/current"; then
      [[ "$mode" == "create-if-missing" ]] && continue
      cmp -s "$tmp/current" "$source" && continue
    fi
    changes="$(jq --arg s "$source" --arg t "$target" '. + [{source: $s, target: $t}]' <<< "$changes")"
  done

  # Delete files under managed prefixes that are no longer distributed centrally.
  local prefix path
  gh api "repos/$ORG/$repo/git/trees/$base_sha?recursive=1" \
    --jq '.tree[] | select(.type == "blob") | .path' > "$tmp/paths"
  while IFS= read -r prefix; do
    while IFS= read -r path; do
      [[ "$path" == "$prefix"* ]] || continue
      jq -e --arg t "$path" 'any(.[]; .target == $t)' <<< "$files" > /dev/null && continue
      changes="$(jq --arg t "$path" '. + [{source: null, target: $t}]' <<< "$changes")"
    done < "$tmp/paths"
  done < <(jq -r '.prune[]?' "$CONFIG")

  local pr_json pr_number pr_node
  pr_json="$(gh api "repos/$ORG/$repo/pulls?state=open&head=$ORG:$BRANCH" --jq '.[0] // {}')"
  pr_number="$(jq -r '.number // empty' <<< "$pr_json")"
  pr_node="$(jq -r '.node_id // empty' <<< "$pr_json")"

  if [[ "$(jq 'length' <<< "$changes")" -eq 0 ]]; then
    log "$repo" "in sync (domain: $domain)"
    echo "| \`$repo\` | $domain | ✅ in sync | |" >> "$SUMMARY"
    if [[ -n "$pr_number" && "$DRY_RUN" != "true" ]]; then
      gh api -X PATCH "repos/$ORG/$repo/pulls/$pr_number" -f state=closed > /dev/null
      log "$repo" "closed obsolete PR #$pr_number"
    fi
    return 0
  fi

  local targets
  targets="$(jq -r '[.[] | if .source then .target else "-" + .target end] | join(",")' <<< "$changes")"

  if [[ "$DRY_RUN" == "true" ]]; then
    log "$repo" "drift detected (domain: $domain): $targets (dry run)"
    echo "| \`$repo\` | $domain | ⚠️ drift (dry run) | $targets |" >> "$SUMMARY"
    return 0
  fi

  local count
  count="$(jq 'length' <<< "$changes")"

  # If an open PR already carries the desired content, avoid pushing again (keeps approvals).
  if [[ -n "$pr_number" ]]; then
    local up_to_date=true
    for ((i = 0; i < count; i++)); do
      source="$(jq -r ".[$i].source // empty" <<< "$changes")"
      target="$(jq -r ".[$i].target" <<< "$changes")"
      if [[ -z "$source" ]]; then
        remote_file "$repo" "$BRANCH" "$target" > /dev/null && { up_to_date=false; break; }
      elif ! remote_file "$repo" "$BRANCH" "$target" > "$tmp/branch" || ! cmp -s "$tmp/branch" "$source"; then
        up_to_date=false
        break
      fi
    done
    if [[ "$up_to_date" == "true" ]]; then
      ensure_review_and_automerge "$repo" "$pr_number" "$pr_node"
      log "$repo" "PR #$pr_number already up to date"
      echo "| \`$repo\` | $domain | 🔁 PR #$pr_number pending | $targets |" >> "$SUMMARY"
      return 0
    fi
  fi

  # Build a single commit on top of the default branch with all changes.
  local base_tree tree_entries='[]' new_tree commit_sha
  base_tree="$(gh api "repos/$ORG/$repo/git/commits/$base_sha" --jq '.tree.sha')"
  for ((i = 0; i < count; i++)); do
    source="$(jq -r ".[$i].source // empty" <<< "$changes")"
    target="$(jq -r ".[$i].target" <<< "$changes")"
    if [[ -z "$source" ]]; then
      tree_entries="$(jq --arg p "$target" \
        '. + [{path: $p, mode: "100644", type: "blob", sha: null}]' <<< "$tree_entries")"
    else
      tree_entries="$(jq --arg p "$target" --rawfile c "$source" \
        '. + [{path: $p, mode: "100644", type: "blob", content: $c}]' <<< "$tree_entries")"
    fi
  done

  new_tree="$(jq -n --arg b "$base_tree" --argjson t "$tree_entries" '{base_tree: $b, tree: $t}' \
    | gh api -X POST "repos/$ORG/$repo/git/trees" --input - --jq '.sha')"
  commit_sha="$(jq -n --arg t "$new_tree" --arg p "$base_sha" --arg m "$TITLE" \
      '{message: $m, tree: $t, parents: [$p]}' \
    | gh api -X POST "repos/$ORG/$repo/git/commits" --input - --jq '.sha')"

  if gh api "repos/$ORG/$repo/git/ref/heads/$BRANCH" > /dev/null 2>&1; then
    gh api -X PATCH "repos/$ORG/$repo/git/refs/heads/$BRANCH" -f sha="$commit_sha" -F force=true > /dev/null
  else
    gh api -X POST "repos/$ORG/$repo/git/refs" -f ref="refs/heads/$BRANCH" -f sha="$commit_sha" > /dev/null
  fi

  if [[ -z "$pr_number" ]]; then
    local body
    body="$(printf '%s\n' \
      "This pull request was opened automatically by the **governance sync** in [\`$ORG/$CENTRAL_REPO\`](https://github.com/$ORG/$CENTRAL_REPO)." \
      "" \
      "Domain: \`$domain\`. Changed files (\`-\` = removed): \`$targets\`" \
      "" \
      "- Review by @$ORG/$REVIEW_TEAM is required (CODEOWNERS)." \
      "- Auto-merge is enabled: it merges once approvals and required checks pass." \
      "- Propose changes to these files in the central repository, not here.")"
    pr_json="$(gh api -X POST "repos/$ORG/$repo/pulls" \
      -f title="$TITLE" -f head="$BRANCH" -f base="$default_branch" -f body="$body")"
    pr_number="$(jq -r '.number' <<< "$pr_json")"
    pr_node="$(jq -r '.node_id' <<< "$pr_json")"
    log "$repo" "opened PR #$pr_number"
  else
    log "$repo" "updated PR #$pr_number"
  fi

  ensure_review_and_automerge "$repo" "$pr_number" "$pr_node"
  echo "| \`$repo\` | $domain | 🚀 PR #$pr_number | $targets |" >> "$SUMMARY"
}

if [[ "${1:-}" == "--repo" ]]; then
  sync_repo "$2"
  exit 0
fi

{
  echo "### Governance sync (dry run: $DRY_RUN)"
  echo
  echo "| Repository | Domain | Status | Files |"
  echo "|---|---|---|---|"
} >> "$SUMMARY"

failures=()
while IFS= read -r repo; do
  [[ -n "$repo" ]] || continue
  # Run each repository in its own process so errexit applies and one failure doesn't stop the rest.
  if ! "$0" --repo "$repo"; then
    log "$repo" "ERROR: synchronization failed"
    echo "| \`$repo\` | | ❌ failed | |" >> "$SUMMARY"
    failures+=("$repo")
  fi
done < <(list_repos)

if [[ ${#failures[@]} -gt 0 ]]; then
  echo "Failed repositories: ${failures[*]}" >&2
  exit 1
fi
