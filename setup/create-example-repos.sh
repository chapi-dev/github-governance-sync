#!/usr/bin/env bash
# Creates the sample repositories used in docs/04-escenarios.md from examples/.
#
#   ORG=my-org ./setup/create-example-repos.sh
#
# Repositories are created private with an initial commit on main. Re-running skips existing ones.
set -euo pipefail

: "${ORG:?ORG is required}"
VISIBILITY="${VISIBILITY:-private}"

for name in sample-service sample-hr-api; do
  if gh api "repos/$ORG/$name" > /dev/null 2>&1; then
    echo "$ORG/$name already exists, skipping"
    continue
  fi
  gh repo create "$ORG/$name" "--$VISIBILITY" --description "Sample repository for the governance sync" > /dev/null
  work="$(mktemp -d)"
  cp -R "examples/$name/." "$work/"
  (
    cd "$work"
    git init -q -b main
    git add -A
    git -c user.name="governance-setup" -c user.email="governance-setup@users.noreply.github.com" \
      commit -q -m "feat: initial sample repository"
    git remote add origin "https://github.com/$ORG/$name.git"
    gh auth setup-git
    git push -q origin main
  )
  rm -rf "$work"
  echo "created $ORG/$name"
done

echo
echo "If the GitHub App is installed on 'Only select repositories', add the new repositories to the installation."
