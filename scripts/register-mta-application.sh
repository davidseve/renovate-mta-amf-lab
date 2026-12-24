#!/usr/bin/env bash
set -euo pipefail

die() { printf '%s\n' "$*" >&2; exit 1; }

if [[ ${1:-} == --help || ${1:-} == -h ]]; then
  printf 'Usage: %s <github-owner/repository> <source-credential-name> [branch]\n' "${0##*/}"
  exit
fi
[[ $# == 2 || $# == 3 ]] || die 'Provide a GitHub repository and a source credential name. See --help.'

repository=$1
identity_name=$2
branch=${3:-main}
app_name=${repository##*/}
repo_url="https://github.com/$repository.git"

[[ $repository =~ ^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9_.-]+$ ]] || die 'Use a GitHub repository in owner/name format.'
[[ -n $identity_name ]] || die 'Provide a source credential name.'
git check-ref-format "refs/heads/$branch" || die "Invalid branch: $branch"

: "${MTA_HUB_URL:?Set the MTA Hub base URL}"
: "${MTA_HUB_NETRC:?Set the path to the Hub netrc file}"
[[ -r $MTA_HUB_NETRC ]] || die 'Cannot read MTA_HUB_NETRC.'
[[ $MTA_HUB_URL == https://* || $MTA_HUB_URL =~ ^http://127\.0\.0\.1:[0-9]+(/.*)?$ ]] ||
  die 'Use HTTPS or a loopback port-forward for MTA Hub.'

hub() {
  local path=$1
  shift
  curl -q --fail --silent --show-error --max-time 25 \
    --netrc-file "$MTA_HUB_NETRC" --header 'Content-Type: application/json' \
    "${MTA_HUB_URL%/}$path" "$@"
}

jq_repo='def normalized: sub("/$"; "") | sub("\\.git$"; "") | ascii_downcase;'
applications=$(hub /applications)
app=$(jq -ce --arg url "$repo_url" --arg name "$app_name" "$jq_repo"'
  [.[] | select(((.repository.url // "") | normalized) == ($url | normalized))] as $matches |
  if ($matches | length) > 1 then error("Multiple applications match the repository URL")
  elif ($matches | length) == 1 then $matches[0]
  elif any(.[]; .name == $name) then error("Application name already belongs to a different repository")
  else {} end
' <<<"$applications")

identity=$(hub /identities | jq -ce --arg name "$identity_name" '
  [.[] | select(.name == $name)] |
  if length > 1 then error("Multiple credentials share the source credential name")
  else first // {} end |
  if . == {} or .kind == "source" then . else error("Credential is not a Source Control credential") end
')

if [[ $app == '{}' ]]; then
  if [[ $identity == '{}' ]]; then
    : "${MTA_SOURCE_USER:?Set the GitHub username to create the Source Control credential}"
    : "${MTA_SOURCE_TOKEN_FILE:?Set the file containing the GitHub token for this repository}"
    [[ -s $MTA_SOURCE_TOKEN_FILE && -r $MTA_SOURCE_TOKEN_FILE ]] || die 'Cannot read a token from MTA_SOURCE_TOKEN_FILE.'
    identity=$(jq -n --arg name "$identity_name" --arg user "$MTA_SOURCE_USER" \
      --rawfile token "$MTA_SOURCE_TOKEN_FILE" '
      {name: $name, kind: "source", user: $user, password: ($token | sub("[\\r\\n]+$"; ""))} |
      select(.password | length > 0)
    ' | hub /identities --request POST --data-binary @-)
  fi
  identity_id=$(jq -er '.id | select(type == "number" and . > 0)' <<<"$identity")
  app=$(jq -n --arg name "$app_name" --arg url "$repo_url" --arg branch "$branch" \
    --argjson identity_id "$identity_id" '
    {
      name: $name,
      repository: {kind: "git", url: $url, branch: $branch},
      identities: [{id: $identity_id, role: "source"}]
    }
  ' | hub /applications --request POST --data-binary @-)
fi

jq -er --arg branch "$branch" --argjson identity "$identity" '
  if .repository.branch == $branch and $identity.id != null and
    any(.identities[]?; .role == "source" and .id == $identity.id)
  then .id | select(type == "number" and . > 0)
  else error("Application does not match the requested branch and Source Control credential") end
' <<<"$app"
