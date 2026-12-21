#!/usr/bin/env bash
set -euo pipefail

: "${CLOUDFLARE_API_TOKEN:?CLOUDFLARE_API_TOKEN is required}"
: "${CLOUDFLARE_ACCOUNT_ID:?CLOUDFLARE_ACCOUNT_ID is required}"

response_file="$(mktemp)"
trap 'rm -f "$response_file"' EXIT

ensure_project() {
  local project="$1"
  local status production_branch
  status="$(curl --silent --show-error --output "$response_file" --write-out '%{http_code}' \
    --header "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
    "https://api.cloudflare.com/client/v4/accounts/${CLOUDFLARE_ACCOUNT_ID}/pages/projects/${project}")"

  if [[ "$status" == "404" ]]; then
    curl --fail-with-body --silent --show-error --request POST \
      "https://api.cloudflare.com/client/v4/accounts/${CLOUDFLARE_ACCOUNT_ID}/pages/projects" \
      --header "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
      --header "Content-Type: application/json" \
      --data "{\"name\":\"${project}\",\"production_branch\":\"live\"}" >/dev/null
    return
  fi

  if [[ "$status" != "200" ]]; then
    cat "$response_file" >&2
    echo "Could not inspect Cloudflare Pages project ${project}." >&2
    exit 1
  fi

  production_branch="$(jq -r '.result.production_branch // empty' "$response_file")"
  if [[ "$production_branch" != "live" ]]; then
    curl --fail-with-body --silent --show-error --request PATCH \
      "https://api.cloudflare.com/client/v4/accounts/${CLOUDFLARE_ACCOUNT_ID}/pages/projects/${project}" \
      --header "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
      --header "Content-Type: application/json" \
      --data '{"production_branch":"live"}' >/dev/null
  fi
}

ensure_project waptia-store
ensure_project waptia-console
