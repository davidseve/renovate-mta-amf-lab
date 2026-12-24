#!/usr/bin/env bash
set -euo pipefail

die() { printf '%s\n' "$*" >&2; exit 1; }

[[ -r .env ]] || die 'Copy .env.example to .env and fill in the empty values.'
source ./.env

: "${APP_REPO:?Set APP_REPO in .env to owner/repository}"
: "${GITHUB_USER:?Set GITHUB_USER in .env}"
: "${GITHUB_SOURCE_PAT:?Set GITHUB_SOURCE_PAT in .env}"
: "${MTA_ADMIN_USER:?Set MTA_ADMIN_USER in .env}"
: "${MTA_ADMIN_PASSWORD:?Set MTA_ADMIN_PASSWORD in .env}"
: "${MTA_ADVISORY_ID:?Set MTA_ADVISORY_ID in .env}"
[[ $APP_REPO =~ ^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9_.-]+$ ]] || die 'Use APP_REPO in owner/repository format.'

ns=openshift-mta
platform=deploy/charts/mta-amf
github_environment=aws
bootstrap="mta-bootstrap-$(date -u +%s%N)"

# Check the target repository and Environment before making cluster changes.
gh api --silent "repos/$APP_REPO/environments/$github_environment"
oc whoami --show-server
hub_host=$(oc -n "$ns" get route mta -o jsonpath='{.spec.host}')
[[ $hub_host =~ ^[A-Za-z0-9.-]+$ ]] || die 'Could not determine the MTA route hostname.'
export MTA_HUB_URL="https://$hub_host/hub"

umask 077
workdir=$(mktemp -d)
bootstrap_secret=''
cleanup() {
  rm -rf -- "$workdir"
  if [[ -n $bootstrap_secret ]]; then
    oc -n "$ns" delete secret "$bootstrap_secret" --ignore-not-found >/dev/null
  fi
}
trap cleanup EXIT

netrc_quote() {
  local value=$1
  value=${value//\\/\\\\}
  printf '"%s"' "${value//\"/\\\"}"
}

write_netrc() {
  printf 'machine %s login %s password %s\n' \
    "$1" "$(netrc_quote "$MTA_ADMIN_USER")" "$(netrc_quote "$MTA_ADMIN_PASSWORD")"
}

export MTA_HUB_NETRC="$workdir/route.netrc"
export MTA_SOURCE_USER="$GITHUB_USER"
export MTA_SOURCE_TOKEN_FILE="$workdir/github-token"
write_netrc "$hub_host" > "$MTA_HUB_NETRC"
write_netrc mta-hub > "$workdir/internal.netrc"
printf '%s' "$GITHUB_SOURCE_PAT" > "$MTA_SOURCE_TOKEN_FILE"
unset GITHUB_SOURCE_PAT MTA_ADMIN_PASSWORD

source_credential="amf-source-${APP_REPO,,}"
source_credential=${source_credential//\//--}
app_id=$(scripts/register-mta-application.sh "$APP_REPO" "$source_credential" main)

oc -n "$ns" create secret generic "$bootstrap" --from-file="netrc=$workdir/internal.netrc"
bootstrap_secret=$bootstrap
helm template "$bootstrap" "$platform" -n "$ns" --set serviceAccountBootstrap.enabled=true \
  --set-string "serviceAccountBootstrap.credentialsSecretName=$bootstrap" \
  --show-only templates/service-account-bootstrap.yaml | oc -n "$ns" create -f -
oc -n "$ns" wait "job/$bootstrap" --for=condition=Complete --timeout=250s

hub() {
  local path=$1
  shift
  curl -q --fail --silent --show-error --max-time 25 --netrc-file "$MTA_HUB_NETRC" \
    --header 'Content-Type: application/json' "$MTA_HUB_URL/$path" "$@"
}

account_id=$(hub serviceaccounts | jq -er '
  [.[] | select(.name == "github-actions-amf")] |
  select(length == 1) | .[0].id | select(type == "number" and . > 0)
')
printf 'MTA_HUB_URL=%s\nMTA_APP_ID=%s\nMTA_ADVISORY_ID=%s\n' \
  "$MTA_HUB_URL" "$app_id" "$MTA_ADVISORY_ID" > "$workdir/github-vars"
gh variable set --repo "$APP_REPO" --env "$github_environment" --env-file "$workdir/github-vars"
hub "serviceaccounts/$account_id/tokens" --data '{"description":"GitHub Actions AMF lab","lifespan":720}' |
  jq -er '.token | strings | select(length > 0)' |
  gh secret set MTA_HUB_TOKEN --repo "$APP_REPO" --env "$github_environment"
printf 'Configured MTA application %s and GitHub Environment %s for %s.\n' "$app_id" "$github_environment" "$APP_REPO"
