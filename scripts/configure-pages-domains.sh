#!/usr/bin/env bash
set -euo pipefail

: "${CLOUDFLARE_API_TOKEN:?CLOUDFLARE_API_TOKEN is required}"
: "${CLOUDFLARE_ACCOUNT_ID:?CLOUDFLARE_ACCOUNT_ID is required}"
: "${CLOUDFLARE_ZONE_ID:?CLOUDFLARE_ZONE_ID for infortts.site is required}"

api() {
  local method="$1" path="$2" body="${3:-}"
  if [[ -n "$body" ]]; then
    curl --fail-with-body --silent --show-error --request "$method" \
      "https://api.cloudflare.com/client/v4${path}" \
      --header "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}" \
      --header "Content-Type: application/json" --data "$body"
  else
    curl --fail-with-body --silent --show-error --request "$method" \
      "https://api.cloudflare.com/client/v4${path}" \
      --header "Authorization: Bearer ${CLOUDFLARE_API_TOKEN}"
  fi
}

ensure_domain() {
  local project="$1" hostname="$2" legacy_project="${3:-}" zone_id="${4:-$CLOUDFLARE_ZONE_ID}"
  local target="${project}.pages.dev"
  local domain_path="/accounts/${CLOUDFLARE_ACCOUNT_ID}/pages/projects/${project}/domains"
  local domains records ids id legacy_path

  domains="$(api GET "$domain_path")"
  records="$(api GET "/zones/${zone_id}/dns_records?name=${hostname}")"
  if jq -e --arg target "$target" 'any(.result[]; .type == "CNAME" and (.content | rtrimstr(".")) == $target)' <<<"$records" >/dev/null \
    && jq -e --arg hostname "$hostname" 'any(.result[]; .name == $hostname)' <<<"$domains" >/dev/null; then
    return
  fi

  if [[ -n "$legacy_project" && "$legacy_project" != "$project" ]]; then
    legacy_path="/accounts/${CLOUDFLARE_ACCOUNT_ID}/pages/projects/${legacy_project}/domains"
    domains="$(api GET "$legacy_path")"
    if jq -e --arg hostname "$hostname" 'any(.result[]; .name == $hostname)' <<<"$domains" >/dev/null; then
      ids="$(jq -r '.result[] | select(.type == "A" or .type == "AAAA" or .type == "CNAME") | .id' <<<"$records")"
      while IFS= read -r id; do
        [[ -n "$id" ]] || continue
        api DELETE "/zones/${zone_id}/dns_records/${id}" >/dev/null
      done <<<"$ids"
      api DELETE "${legacy_path}/${hostname}" >/dev/null
    fi
  fi

  records="$(api GET "/zones/${zone_id}/dns_records?name=${hostname}")"
  ids="$(jq -r --arg target "$target" '.result[] | select(.type == "A" or .type == "AAAA" or (.type == "CNAME" and (.content | rtrimstr(".")) != $target)) | .id' <<<"$records")"
  while IFS= read -r id; do
    [[ -n "$id" ]] || continue
    api DELETE "/zones/${zone_id}/dns_records/${id}" >/dev/null
  done <<<"$ids"

  domains="$(api GET "$domain_path")"
  if ! jq -e --arg hostname "$hostname" 'any(.result[]; .name == $hostname)' <<<"$domains" >/dev/null; then
    api POST "$domain_path" "{\"name\":\"${hostname}\"}" >/dev/null
  fi

  records="$(api GET "/zones/${zone_id}/dns_records?name=${hostname}")"
  if ! jq -e --arg target "$target" 'any(.result[]; .type == "CNAME" and (.content | rtrimstr(".")) == $target)' <<<"$records" >/dev/null; then
    api POST "/zones/${zone_id}/dns_records" \
      "{\"type\":\"CNAME\",\"name\":\"${hostname}\",\"content\":\"${target}\",\"ttl\":1,\"proxied\":true}" >/dev/null
  fi
}

ensure_domain waptia-console console.waptia.infortts.site
