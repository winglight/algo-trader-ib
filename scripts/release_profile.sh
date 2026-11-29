#!/usr/bin/env bash
# Read validated data without sourcing generated shell code.
ati_load_deployment_profile() {
  local profile_root="$1" values key value
  values="$(python3 "$profile_root/scripts/release_profile.py" --root "$profile_root" env)" || return $?
  while IFS='=' read -r key value; do
    [ -n "$key" ] || continue
    export "$key=$value"
  done <<< "$values"
  ADAPTERS_REPOSITORY="$ATI_ADAPTERS_REPOSITORY"
  ADAPTERS_REF="$ATI_ADAPTERS_REF"
  ADAPTERS_ARCHIVE_URL="$ATI_ADAPTERS_ARCHIVE_URL"
  ADAPTERS_ARCHIVE_SHA256="$ATI_ADAPTERS_ARCHIVE_SHA256"
}
