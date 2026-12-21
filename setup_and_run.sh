#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

RED=$'\033[31m'
RESET=$'\033[0m'
INSTALL_ERROR_REPORTED=0

print_error() {
  printf '%sERROR: %s%s\n' "$RED" "$*" "$RESET" >&2
}

stop_on_install_error() {
  local rc=$? failed_command="${BASH_COMMAND:-unknown}" failed_line="${BASH_LINENO[0]:-unknown}"
  trap - ERR
  INSTALL_ERROR_REPORTED=1
  print_error "Installation stopped immediately."
  print_error "Exit code ${rc} at line ${failed_line}: ${failed_command}"
  print_error "No automatic rollback was attempted by this launcher; any connector-only recovery is reported above. Inspect the failed state before rerunning."
  exit "$rc"
}

finish_install() {
  local rc=$? cleanup_rc=0
  trap - EXIT
  set +e
  if declare -F cleanup_candidates >/dev/null 2>&1; then
    cleanup_candidates || cleanup_rc=$?
    if [ "$rc" -eq 0 ] && [ "$cleanup_rc" -ne 0 ]; then rc=$cleanup_rc; fi
  fi
  if [ "$rc" -ne 0 ] && [ "$INSTALL_ERROR_REPORTED" -ne 1 ]; then
    print_error "Installation stopped with exit code ${rc}. No automatic rollback was attempted by this launcher; inspect any connector-only recovery report above."
  fi
  exit "$rc"
}

trap stop_on_install_error ERR
trap finish_install EXIT

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MIDDLE_DIR="${ROOT_DIR}/middle"
ATI_REQUESTED_ENVIRONMENT_DIR="${ATI_ENVIRONMENT_DIR:-}"
export ATI_ENVIRONMENT_DIR="${ATI_ENVIRONMENT_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/ati/environment}"
APP_URL="${ATI_APP_URL:-}"
ADAPTERS_REPOSITORY="${ATI_ADAPTERS_REPOSITORY:-winglight/algo-trader-broker-adapters}"
ADAPTERS_REF="${ATI_ADAPTERS_REF:-main}"
ADAPTERS_ARCHIVE_URL="${ATI_ADAPTERS_ARCHIVE_URL:-https://github.com/${ADAPTERS_REPOSITORY}/archive/refs/heads/${ADAPTERS_REF}.tar.gz}"
ADAPTERS_ARCHIVE_SHA256="${ATI_ADAPTERS_ARCHIVE_SHA256:-}"
# shellcheck source=scripts/installer_lib.sh
source "${ROOT_DIR}/scripts/installer_lib.sh"

source "${ROOT_DIR}/scripts/component_modes.sh"
COMPONENTS=""
AGENT_PROVIDER=""
PREVIOUS_COMPONENTS="$(ati_detect_components "$ROOT_DIR" "$ATI_ENVIRONMENT_DIR")"
STUDIO_CONNECT="${ATI_STUDIO_CONNECT:-auto}"
NON_INTERACTIVE=0
DRY_RUN=0
UPDATE_MODE=0
LOCAL_IMAGE_TAG=""
ENABLED_ADAPTERS=""
INITIAL_ADAPTER=""
ALPACA_DATA_FEED=""
PROJECTX_MODE=""
PROJECTX_API_BASE_URL=""
REDIS_PASSWORD_FILE="${ATI_REDIS_PASSWORD_FILE:-}"
MARIADB_PASSWORD_FILE="${ATI_MARIADB_PASSWORD_FILE:-}"
ADMIN_PASSWORD_FILE="${ATI_ADMIN_PASSWORD_FILE:-}"
IBKR_USERNAME_FILE="${ATI_IBKR_USERNAME_FILE:-}"
IBKR_PASSWORD_FILE="${ATI_IBKR_PASSWORD_FILE:-}"
IBKR_VNC_PASSWORD_FILE="${ATI_IBKR_VNC_PASSWORD_FILE:-}"
ALPACA_API_KEY_ID_FILE="${ATI_ALPACA_API_KEY_ID_FILE:-}"
ALPACA_SECRET_KEY_FILE="${ATI_ALPACA_SECRET_KEY_FILE:-}"
OKX_API_KEY_FILE="${ATI_OKX_API_KEY_FILE:-}"
OKX_SECRET_KEY_FILE="${ATI_OKX_SECRET_KEY_FILE:-}"
OKX_PASSPHRASE_FILE="${ATI_OKX_PASSPHRASE_FILE:-}"
PROJECTX_USERNAME_FILE="${ATI_PROJECTX_USERNAME_FILE:-}"
PROJECTX_API_KEY_FILE="${ATI_PROJECTX_API_KEY_FILE:-}"
PROJECTX_ACCOUNT_FILE="${ATI_PROJECTX_ACCOUNT_FILE:-}"
PREPARED_PLUGIN_DIR=""
PREPARED_PLUGIN_BUILD_DIR=""
PLUGIN_BACKUP_DIR=""
PLUGIN_ACTIVATED=0

usage() {
  cat <<'EOF'
Usage: setup_and_run.sh [options]

  --components research|trading|agent|research,agent|trading,agent|all|all,agent
                                    Agent is optional; all retains research + trading.
                                    New install default: all; updates preserve components.
  --studio-connect                 Explicitly connect Studio after local installation.
  --agent-provider codex|claude     Interactive installs ask; updates reuse saved selection.
  --no-studio-connect              Skip connector changes; retain any installed connector.
  --non-interactive
  --update
  --local-images TAG                Use Trader images built with Docker Bake.
  --enabled-adapters sim[,ibkr_paper][,alpaca_paper][,ccxt_crypto][,projectx_topstep]
  --initial-adapter sim|ibkr_paper|alpaca_paper|ccxt_crypto|projectx_topstep
  --alpaca-data-feed iex|sip
  --projectx-mode dry_run|read_only
  --projectx-api-base-url URL
  --redis-password-file PATH
  --mariadb-password-file PATH
  --admin-password-file PATH
  --ibkr-username-file PATH
  --ibkr-password-file PATH
  --ibkr-vnc-password-file PATH
  --alpaca-api-key-id-file PATH
  --alpaca-secret-key-file PATH
  --okx-api-key-file PATH
  --okx-secret-key-file PATH
  --okx-passphrase-file PATH
  --projectx-username-file PATH
  --projectx-api-key-file PATH
  --projectx-account-file PATH
  --dry-run

Secret values are accepted only through prompts or permission-controlled files.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --components) [ "$#" -ge 2 ] || { echo "Missing value for $1" >&2; exit 2; }; COMPONENTS="$2"; shift 2 ;;
    --agent-provider) [ "$#" -ge 2 ] || { echo "Missing value for $1" >&2; exit 2; }; AGENT_PROVIDER="$2"; shift 2 ;;
    --studio-connect) STUDIO_CONNECT=1; shift ;;
    --no-studio-connect) STUDIO_CONNECT=0; shift ;;
    --non-interactive) NON_INTERACTIVE=1; shift ;;
    --update) UPDATE_MODE=1; shift ;;
    --local-images) [ "$#" -ge 2 ] && [ -n "$2" ] || { echo "Missing image tag for $1" >&2; exit 2; }; LOCAL_IMAGE_TAG="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --enabled-adapters) [ "$#" -ge 2 ] || { echo "Missing value for $1" >&2; exit 2; }; ENABLED_ADAPTERS="$2"; shift 2 ;;
    --initial-adapter) [ "$#" -ge 2 ] || { echo "Missing value for $1" >&2; exit 2; }; INITIAL_ADAPTER="$2"; shift 2 ;;
    --alpaca-data-feed) [ "$#" -ge 2 ] || { echo "Missing value for $1" >&2; exit 2; }; ALPACA_DATA_FEED="$2"; shift 2 ;;
    --projectx-mode) [ "$#" -ge 2 ] || { echo "Missing value for $1" >&2; exit 2; }; PROJECTX_MODE="$2"; shift 2 ;;
    --projectx-api-base-url) [ "$#" -ge 2 ] || { echo "Missing value for $1" >&2; exit 2; }; PROJECTX_API_BASE_URL="$2"; shift 2 ;;
    --redis-password-file) REDIS_PASSWORD_FILE="$2"; shift 2 ;;
    --mariadb-password-file) MARIADB_PASSWORD_FILE="$2"; shift 2 ;;
    --admin-password-file) ADMIN_PASSWORD_FILE="$2"; shift 2 ;;
    --ibkr-username-file) IBKR_USERNAME_FILE="$2"; shift 2 ;;
    --ibkr-password-file) IBKR_PASSWORD_FILE="$2"; shift 2 ;;
    --ibkr-vnc-password-file) IBKR_VNC_PASSWORD_FILE="$2"; shift 2 ;;
    --alpaca-api-key-id-file) ALPACA_API_KEY_ID_FILE="$2"; shift 2 ;;
    --alpaca-secret-key-file) ALPACA_SECRET_KEY_FILE="$2"; shift 2 ;;
    --okx-api-key-file) OKX_API_KEY_FILE="$2"; shift 2 ;;
    --okx-secret-key-file) OKX_SECRET_KEY_FILE="$2"; shift 2 ;;
    --okx-passphrase-file) OKX_PASSPHRASE_FILE="$2"; shift 2 ;;
    --projectx-username-file) PROJECTX_USERNAME_FILE="$2"; shift 2 ;;
    --projectx-api-key-file) PROJECTX_API_KEY_FILE="$2"; shift 2 ;;
    --projectx-account-file) PROJECTX_ACCOUNT_FILE="$2"; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    --alpaca-secret-key|--alpaca-api-key-id|--ibkr-password|--ibkr-username|--okx-api-key|--okx-secret-key|--okx-passphrase|--projectx-username|--projectx-api-key|--projectx-account)
      echo "Plaintext credential arguments are forbidden; use the corresponding --*-file option." >&2
      exit 2
      ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

if [ -n "$LOCAL_IMAGE_TAG" ] && { [ "$LOCAL_IMAGE_TAG" = latest ] || ! [[ "$LOCAL_IMAGE_TAG" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}$ ]]; }; then
  echo "--local-images requires a valid, non-latest image tag." >&2
  exit 2
fi
case "$STUDIO_CONNECT" in auto|0|1) ;; *) echo "Invalid ATI_STUDIO_CONNECT; use auto, 0 or 1." >&2; exit 2 ;; esac

has_cmd() { command -v "$1" >/dev/null 2>&1; }

run_as_root() {
  local purpose="$1" answer
  shift
  if [ "$(id -u)" = "0" ]; then
    "$@"
  else
    printf 'Administrator permission required: %s\n' "$purpose" >&2
    if [ "$NON_INTERACTIVE" = 1 ] || [ ! -t 0 ]; then
      echo "Cannot request administrator authentication in non-interactive mode. Ask the administrator to perform the operation above before retrying." >&2
      return 1
    fi
    has_cmd sudo || { echo "sudo is unavailable; ask the administrator to perform the operation above." >&2; return 1; }
    echo "sudo will request your local computer administrator/login password (not an ATI or broker password). Typed characters are not displayed." >&2
    printf 'Allow this operation / 允许此操作? [y/N]: ' >&2
    IFS= read -r answer || return 1
    case "$answer" in y|Y) sudo -p 'ATI system operation — local administrator password: ' "$@" ;; *) echo "Administrator operation cancelled." >&2; return 1 ;; esac
  fi
}

# Installation files belong to the invoking user. Never retry a failed file
# operation with sudo: an I/O error is not evidence that elevation is needed.
run_install_operation() {
  local purpose="$1" rc
  shift
  if "$@"; then return 0; else rc=$?; fi
  printf 'Cannot %s (exit %s). Check the filesystem error above and installation directory permissions. If an older installation is administrator-owned, ask its owner/administrator to resolve access before retrying; no automatic sudo or permission changes were attempted.\n' "$purpose" "$rc" >&2
  return "$rc"
}

ensure_install_data_directory() {
  local data_dir="${ROOT_DIR}/data" connector_dir="${ROOT_DIR}/data/connector"
  run_install_operation "create installation data directory ${data_dir}" mkdir -p "$data_dir" || return $?
  if [ ! -w "$data_dir" ] || [ ! -x "$data_dir" ]; then
    printf 'Installation data directory is not writable/searchable: %s. Ask its owner/administrator to resolve access before retrying; no automatic sudo or permission changes were attempted.\n' "$data_dir" >&2
    return 1
  fi
  if [ -L "$connector_dir" ] || { [ -e "$connector_dir" ] && [ ! -d "$connector_dir" ]; }; then
    printf 'Connector mount target must be a regular directory: %s; existing path was preserved.\n' "$connector_dir" >&2
    return 1
  fi
  # Compose overlays a read-only connector bind inside the /app/data bind.
  # Docker Desktop must not have to mkdir this nested target in the parent bind.
  # This is only a mountpoint; credentials remain in ATI_ENVIRONMENT_DIR/trading.
  run_install_operation "prepare nested connector mount target ${connector_dir}" mkdir -p "$connector_dir"
}

ensure_docker() {
  if has_cmd docker && docker compose version >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    return 0
  fi
  echo "Docker is not ready. Running public/scripts/install_docker.sh ..."
  bash "${ROOT_DIR}/scripts/install_docker.sh"
  docker compose version >/dev/null 2>&1 && docker info >/dev/null 2>&1 || {
    echo "Docker is installed but not ready." >&2
    return 1
  }
}

ensure_shared_network() {
  local network_name="$1"
  [ -n "$network_name" ] || {
    echo "Shared Docker network name must not be empty." >&2
    return 1
  }
  if docker network inspect "$network_name" >/dev/null 2>&1; then
    return 0
  fi
  echo "Creating shared Docker network: ${network_name}"
  docker network create "$network_name" >/dev/null 2>&1 ||
    docker network inspect "$network_name" >/dev/null 2>&1
}

migrate_legacy_compose_owned_shared_network() {
  local network_name="$1"
  local marker="${ROOT_DIR}/data/.shared-network-external-v1"
  local legacy_owner container_id service
  [ -f "$marker" ] && return 0

  legacy_owner="$(docker network inspect --format '{{index .Labels "com.docker.compose.project"}}' "$network_name" 2>/dev/null || true)"
  if [ "$legacy_owner" = "middle" ]; then
    echo "Migrating legacy Compose-owned shared network without removing data volumes..."
    for service in redis mariadb ib-gateway; do
      container_id="$(docker compose --env-file "${MIDDLE_DIR}/.env" \
        -p "$legacy_owner" -f "${MIDDLE_DIR}/docker-compose.yml" \
        --profile ib ps -aq "$service" 2>/dev/null || true)"
      [ -z "$container_id" ] || docker rm -f "$container_id" >/dev/null
    done
  fi
}

mark_shared_network_migrated() {
  ensure_install_data_directory || return $?
  run_install_operation "write shared-network migration marker" touch "${ROOT_DIR}/data/.shared-network-external-v1"
}

ensure_ib_gateway_settings_permissions() {
  local settings_dir="${MIDDLE_DIR}/data/ib-gateway/tws_settings"
  mkdir -p "$settings_dir"
  local owner
  owner="$(stat -c '%u:%g' "$settings_dir" 2>/dev/null || stat -f '%u:%g' "$settings_dir")" || return $?
  if [ "$owner" = "1000:1000" ]; then
    return 0
  fi
  echo "Setting IB Gateway settings ownership to 1000:1000 ..."
  run_as_root "Set IB Gateway container settings ownership to UID:GID 1000:1000 in ${settings_dir}" chown -R 1000:1000 "$settings_dir"
}

current_or_example() {
  local real="$1" example="$2" key="$3" value
  value="$(read_env_value "$real" "$key")"
  if [ -n "$value" ]; then printf '%s' "$value"; else read_env_value "$example" "$key"; fi
}

resolve_redis_volume_name() {
  local configured compose_file middle_env container_id mounted_name project_name
  configured="${ATI_PRESERVED_REDIS_VOLUME_NAME:-}"
  if [ -n "$configured" ]; then
    printf '%s' "$configured"
    return
  fi
  configured="$(read_env_value "${MIDDLE_DIR}/.env" ATI_REDIS_VOLUME_NAME)"
  [ -n "$configured" ] || configured="$(read_env_value "${ROOT_DIR}/.env" ATI_REDIS_VOLUME_NAME)"
  if [ -n "$configured" ]; then
    printf '%s' "$configured"
    return
  fi

  compose_file="${MIDDLE_DIR}/docker-compose.yml"
  middle_env="${MIDDLE_DIR}/.env"
  if [ -f "$compose_file" ]; then
    if [ -f "$middle_env" ]; then
      container_id="$(docker compose --env-file "$middle_env" -f "$compose_file" ps -q redis 2>/dev/null || true)"
    else
      container_id="$(docker compose -f "$compose_file" ps -q redis 2>/dev/null || true)"
    fi
    if [ -n "$container_id" ]; then
      mounted_name="$(docker inspect --format '{{range .Mounts}}{{if eq .Destination "/data"}}{{.Name}}{{end}}{{end}}' "$container_id" 2>/dev/null || true)"
      if [ -n "$mounted_name" ]; then
        printf '%s' "$mounted_name"
        return
      fi
    fi
  fi

  project_name="$(read_env_value "${ROOT_DIR}/.env" COMPOSE_PROJECT_NAME)"
  [ -n "$project_name" ] || project_name="ati-local-runtime"
  printf '%s-redis-data' "$project_name"
}

legacy_enabled_adapters() {
  local mode
  mode="$(read_env_value "${ROOT_DIR}/.env" BROKER_ADAPTER_MODE)"
  case "$mode" in
    ib) printf 'sim,ibkr_paper' ;;
    *) printf 'sim' ;;
  esac
}

legacy_initial_adapter() {
  local mode
  mode="$(read_env_value "${ROOT_DIR}/.env" BROKER_ADAPTER_MODE)"
  case "$mode" in ib) printf 'ibkr_paper' ;; *) printf 'sim' ;; esac
}

choose_interactive_adapters() {
  local existing key sequence cursor=1 index selected_count first_render=1
  local labels=("Sim (required)" "IBKR Paper" "Alpaca Paper" "OKX Demo Spot + USDT Perpetual" "ProjectX / Topstep (dry-run or provider read-only)")
  local selected=(1 0 0 0 0)
  existing="$(read_env_value "${ROOT_DIR}/.env" BROKER_RUNNER_ENABLED_ADAPTERS)"
  [ -n "$existing" ] || existing="$(legacy_enabled_adapters)"
  contains_profile "$existing" ibkr_paper && selected[1]=1
  contains_profile "$existing" alpaca_paper && selected[2]=1
  contains_profile "$existing" ccxt_crypto && selected[3]=1
  contains_profile "$existing" projectx_topstep && selected[4]=1

  if [ ! -t 0 ] || [ ! -t 1 ] || [ "${TERM:-dumb}" = "dumb" ]; then
    echo "Interactive adapter selection requires a terminal." >&2
    echo "Rerun in a terminal, or use --non-interactive with --enabled-adapters." >&2
    return 1
  fi

  while true; do
    [ "$first_render" = "1" ] || printf '\033[7A'
    first_render=0
    selected_count=$((selected[0] + selected[1] + selected[2] + selected[3] + selected[4]))
    printf '\r\033[2KSelect adapters (%s/5 selected):\n' "$selected_count"
    index=0
    while [ "$index" -lt 5 ]; do
      printf '\r\033[2K'
      if [ "$index" -eq "$cursor" ]; then
        printf '\033[36m› '
      else
        printf '  '
      fi
      if [ "${selected[$index]}" = "1" ]; then
        printf '● %s' "${labels[$index]}"
      else
        printf '○ %s' "${labels[$index]}"
      fi
      [ "$index" -eq "$cursor" ] && printf '\033[0m'
      printf '\n'
      index=$((index + 1))
    done
    printf '\r\033[2K↑/↓ Move  |  Space Select  |  Enter Confirm\n'

    key=""
    if ! IFS= read -r -s -n 1 key; then
      printf '\n'
      return 1
    fi
    case "$key" in
      $'\x1b')
        sequence=""
        IFS= read -r -s -n 2 -t 1 sequence || true
        case "$sequence" in
          '[A'|'OA')
            cursor=$((cursor - 1))
            [ "$cursor" -ge 1 ] || cursor=4
            ;;
          '[B'|'OB')
            cursor=$((cursor + 1))
            [ "$cursor" -le 4 ] || cursor=1
            ;;
        esac
        ;;
      ' ')
        if [ "${selected[$cursor]}" = "1" ]; then
          selected[$cursor]=0
        else
          selected[$cursor]=1
        fi
        ;;
      '')
        ENABLED_ADAPTERS=sim
        [ "${selected[1]}" = "1" ] && ENABLED_ADAPTERS="${ENABLED_ADAPTERS},ibkr_paper"
        [ "${selected[2]}" = "1" ] && ENABLED_ADAPTERS="${ENABLED_ADAPTERS},alpaca_paper"
        [ "${selected[3]}" = "1" ] && ENABLED_ADAPTERS="${ENABLED_ADAPTERS},ccxt_crypto"
        [ "${selected[4]}" = "1" ] && ENABLED_ADAPTERS="${ENABLED_ADAPTERS},projectx_topstep"
        printf '\n'
        return
        ;;
    esac
  done
}

choose_interactive_initial() {
  local choices=(sim) choice default_index=1 index=1 existing
  contains_profile "$ENABLED_ADAPTERS" ibkr_paper && choices+=(ibkr_paper)
  contains_profile "$ENABLED_ADAPTERS" alpaca_paper && choices+=(alpaca_paper)
  contains_profile "$ENABLED_ADAPTERS" ccxt_crypto && choices+=(ccxt_crypto)
  contains_profile "$ENABLED_ADAPTERS" projectx_topstep && choices+=(projectx_topstep)
  if [ "${#choices[@]}" -eq 1 ]; then
    INITIAL_ADAPTER=sim
    echo "Initial adapter: Sim (the only enabled adapter)."
    return
  fi
  existing="$(read_env_value "${ROOT_DIR}/.env" BROKER_RUNNER_DEFAULT_ADAPTER_ID)"
  [ -n "$existing" ] || existing="$(legacy_initial_adapter)"
  echo "Choose initial adapter:"
  for choice in "${choices[@]}"; do
    [ "$choice" = "$existing" ] && default_index="$index"
    case "$choice" in
      sim) echo "  ${index}) Sim Adapter" ;;
      ibkr_paper) echo "  ${index}) IBKR Paper Adapter" ;;
      alpaca_paper) echo "  ${index}) Alpaca Paper Adapter" ;;
      ccxt_crypto) echo "  ${index}) OKX Demo Spot + USDT Perpetual (CCXT)" ;;
      projectx_topstep) echo "  ${index}) ProjectX / Topstep controlled profile" ;;
    esac
    index=$((index + 1))
  done
  while true; do
    choice="$(prompt_value "Selection" "$default_index" 0)"
    case "$choice" in
      ''|*[!0-9]*) echo "Choose a listed number." >&2 ;;
      *)
        if [ "$choice" -ge 1 ] && [ "$choice" -le "${#choices[@]}" ]; then
          INITIAL_ADAPTER="${choices[$((choice - 1))]}"
          return
        fi
        echo "Choose a listed number." >&2
        ;;
    esac
  done
}

resolve_secret() {
  local current="$1" file="$2" label="$3" prompt="$4"
  if [ "$NON_INTERACTIVE" = "1" ]; then
    configured_existing_or_file "$current" "$file" "$label"
  elif [ -n "$file" ]; then
    read_secret_file "$file" "$label"
  else
    prompt_value "$prompt" "$current" 1
  fi
}

generate_secret() {
  od -An -N24 -tx1 /dev/urandom | tr -d ' \n'
}

resolve_managed_secret() {
  local env_file="$1" key="$2" file="$3" label="$4" existing
  if [ -n "$file" ]; then
    read_secret_file "$file" "$label"
  else
    existing="$(read_env_value "$env_file" "$key")"
    if [ -n "$existing" ]; then
      printf '%s' "$existing"
    else
      generate_secret
    fi
  fi
}

sha256_file() {
  if has_cmd sha256sum; then sha256sum "$1" | awk '{print $1}'; else shasum -a 256 "$1" | awk '{print $1}'; fi
}

prepare_selected_adapter_plugins() {
  local broker_runner_image="$1" archive archive_url separator extract_root wheelhouse lock_file runtime_arch
  local line_arch package version filename checksum url target actual selected_count
  ensure_install_data_directory || return $?
  # Stage on the destination filesystem so activation uses directory renames,
  # never a cross-filesystem copy into the live plugin directory.
  PREPARED_PLUGIN_DIR="$(mktemp -d "${ROOT_DIR}/data/.broker-plugins.candidate.XXXXXX")" || return $?
  if ! contains_profile "$ENABLED_ADAPTERS" ibkr_paper && ! contains_profile "$ENABLED_ADAPTERS" alpaca_paper; then
    return 0
  fi

  PREPARED_PLUGIN_BUILD_DIR="$(mktemp -d "${ROOT_DIR}/.adapter-plugin-build.XXXXXX")"
  archive="${PREPARED_PLUGIN_BUILD_DIR}/adapters.tar.gz"
  extract_root="${PREPARED_PLUGIN_BUILD_DIR}/source"
  wheelhouse="${PREPARED_PLUGIN_BUILD_DIR}/wheelhouse"
  lock_file="${ROOT_DIR}/docker/alpaca-runtime-wheels.lock"

  archive_url="$ADAPTERS_ARCHIVE_URL"
  case "$archive_url" in
    https://github.com/*/archive/refs/heads/*.tar.gz*)
      case "$archive_url" in *\?*) separator='&' ;; *) separator='?' ;; esac
      archive_url="${archive_url}${separator}ati_cache_bust=$(date -u +%s)"
      ;;
  esac
  echo "Downloading latest Adapter source: ${ADAPTERS_REPOSITORY}@${ADAPTERS_REF}"
  curl -fsSL --retry 3 --retry-all-errors --connect-timeout 20 "$archive_url" -o "$archive"
  actual="$(sha256_file "$archive")"
  if [ -n "$ADAPTERS_ARCHIVE_SHA256" ] && [ "$actual" != "$ADAPTERS_ARCHIVE_SHA256" ]; then
    echo "Adapter source checksum verification failed: expected ${ADAPTERS_ARCHIVE_SHA256}, got ${actual}" >&2
    return 1
  fi
  echo "Adapter source sha256: ${actual}"
  mkdir -p "$extract_root"
  tar -xzf "$archive" --strip-components=1 -C "$extract_root"

  if contains_profile "$ENABLED_ADAPTERS" alpaca_paper; then
    runtime_arch="$(docker info --format '{{.Architecture}}')"
    case "$runtime_arch" in
      amd64|x86_64) runtime_arch=amd64 ;;
      arm64|aarch64) runtime_arch=arm64 ;;
      *) echo "Unsupported Docker architecture for Alpaca Adapter: ${runtime_arch:-unknown}" >&2; return 1 ;;
    esac
    [ -f "$lock_file" ] || { echo "Alpaca runtime wheel lock is missing." >&2; return 1; }
    mkdir -p "$wheelhouse"
    : >"${wheelhouse}/SHA256SUMS"
    selected_count=0
    while IFS='|' read -r line_arch package version filename checksum url; do
      case "$line_arch" in ''|'#'*) continue ;; esac
      [ "$line_arch" = "any" ] || [ "$line_arch" = "$runtime_arch" ] || continue
      target="${wheelhouse}/${filename}"
      echo "Downloading locked Adapter dependency: ${package}==${version} (${line_arch})"
      curl -fsSL --retry 3 --retry-all-errors --connect-timeout 20 "$url" -o "$target"
      actual="$(sha256_file "$target")"
      [ "$actual" = "$checksum" ] || {
        echo "Wheel checksum verification failed for ${package}==${version}." >&2
        return 1
      }
      printf '%s  %s\n' "$checksum" "$filename" >>"${wheelhouse}/SHA256SUMS"
      selected_count=$((selected_count + 1))
    done <"$lock_file"
    [ "$selected_count" -eq 7 ] || {
      echo "Alpaca Adapter dependency lock must select exactly seven artifacts for ${runtime_arch}." >&2
      return 1
    }
  fi

  if contains_profile "$ENABLED_ADAPTERS" ibkr_paper; then
    echo "Installing selected Adapter plugin: ibkr_paper"
    docker run --rm --pull=never --user "$(id -u):$(id -g)" -e HOME=/tmp \
      -v "${PREPARED_PLUGIN_BUILD_DIR}:/plugin-build" \
      -v "${PREPARED_PLUGIN_DIR}:/plugins" \
      --entrypoint python "$broker_runner_image" -m pip install \
      --target /plugins --no-cache-dir --no-index --no-deps --no-build-isolation \
      /plugin-build/source/packages/ibkr-paper
  fi
  if contains_profile "$ENABLED_ADAPTERS" alpaca_paper; then
    echo "Installing selected Adapter plugin: alpaca_paper"
    docker run --rm --pull=never --user "$(id -u):$(id -g)" -e HOME=/tmp \
      -v "${PREPARED_PLUGIN_BUILD_DIR}:/plugin-build" \
      -v "${PREPARED_PLUGIN_DIR}:/plugins" \
      --entrypoint sh "$broker_runner_image" -lc \
      'cd /plugin-build/wheelhouse && sha256sum -c SHA256SUMS && python -m pip install --target /plugins --no-cache-dir --no-index --no-deps ./*.whl && python -m pip install --target /plugins --no-cache-dir --no-index --no-deps --no-build-isolation /plugin-build/source/packages/alpaca-paper'
    mkdir -p "${PREPARED_PLUGIN_DIR}/.metadata"
    cp "${ROOT_DIR}/docker/alpaca-paper.spdx.json" "${PREPARED_PLUGIN_DIR}/.metadata/alpaca-paper.spdx.json"
  fi
}

validate_candidates() {
  local root_env="$1" middle_env="$2" broker_runner_image="$3" plugin_dir="$4"
  validate_enabled_adapters "$ENABLED_ADAPTERS"
  validate_initial_adapter "$ENABLED_ADAPTERS" "$INITIAL_ADAPTER"
  case "$ALPACA_DATA_FEED" in iex|sip) ;; *) echo "Alpaca data feed must be iex or sip." >&2; return 1 ;; esac
  docker compose --env-file "$middle_env" -f "${MIDDLE_DIR}/docker-compose.yml" config -q
  docker compose --env-file "$root_env" -f "${ROOT_DIR}/docker-compose.yml" config -q
  docker run --rm --pull=never --env-file "$root_env" \
    -e PYTHONPATH=/plugins:/app/packages/ati-shared-sdk/src:/app/src \
    -v "${plugin_dir}:/plugins:ro" \
    --entrypoint python "$broker_runner_image" -c \
    'from importlib import metadata; from src.broker_runner.settings import BrokerRunnerSettings; from src.broker_runner.profile_registry import AdapterProfileRegistry, ENTRY_POINT_GROUP; import os; s=BrokerRunnerSettings.from_env(); parsed={p:s.profile_settings(p, os.environ) for p in s.enabled_adapter_ids}; entries={e.name:e for e in metadata.entry_points().select(group=ENTRY_POINT_GROUP)}; selected=[p for p in s.enabled_adapter_ids if p in {"ibkr_paper", "alpaca_paper", "ccxt_crypto"}]; missing_entries=[p for p in selected if p not in entries]; assert not missing_entries, f"Selected Adapter plugin entry points were not installed: {missing_entries}"; [entries[p].load() for p in selected]; r=AdapterProfileRegistry(s.enabled_adapter_ids, os.environ); missing=[p for p in s.enabled_adapter_ids if not r.state(p).installed]; assert not missing, f"Selected Adapter plugins were not installed: {missing}"; projectx=parsed.get("projectx_topstep"); assert projectx is None or (projectx.get("execution_mode") in {"dry_run", "read_only"} and projectx.get("live", False) is False and not projectx.get("provider_api_activation_enabled", False)), f"Public ProjectX mode must remain dry_run/read_only and non-live: {projectx}"; adapter=r.load("ccxt_crypto") if "ccxt_crypto" in s.enabled_adapter_ids else None; capabilities=adapter.manifest().capabilities if adapter else None; asset_classes=set(capabilities.asset_classes) if capabilities else set(); assert adapter is None or {"CRYPTO_SPOT", "CRYPTO_PERPETUAL"}.issubset(asset_classes), f"ccxt_crypto must expose unified Spot and Perpetual capabilities: {asset_classes}"; native=dict(capabilities.native or {}) if capabilities else {}; assert adapter is None or native.get("executionTargets", {}).get("CRYPTO_PERPETUAL") == "okx-perpetual-demo-paper-1", "ccxt_crypto perpetual execution target is missing"; assert adapter is None or native.get("marketDataTargets", {}).get("CRYPTO_PERPETUAL") == "okx-perpetual-demo-market-1", "ccxt_crypto perpetual market-data target is missing"; policy=native.get("perpetualPolicy", {}) if native else {}; assert adapter is None or (policy.get("positionMode") == "ONE_WAY" and policy.get("marginMode") == "ISOLATED" and str(policy.get("fixedLeverage")) == "2"), f"ccxt_crypto perpetual policy is invalid: {policy}"'
}

activate_prepared_plugins() {
  local plugin_dir="${ROOT_DIR}/data/broker-plugins" rc
  [ -n "$PREPARED_PLUGIN_DIR" ] && [ -d "$PREPARED_PLUGIN_DIR" ] && [ ! -L "$PREPARED_PLUGIN_DIR" ] || {
    echo "Prepared Adapter plugin directory is missing or unsafe; activation aborted." >&2; return 1;
  }
  if [ -L "$plugin_dir" ] || { [ -e "$plugin_dir" ] && [ ! -d "$plugin_dir" ]; }; then
    echo "Existing Adapter plugin path is not a regular directory; activation aborted without replacing it." >&2
    return 1
  fi
  ensure_install_data_directory || return $?
  PLUGIN_BACKUP_DIR="$(mktemp -d "${ROOT_DIR}/data/.broker-plugins.previous.XXXXXX")" || return $?
  if [ -d "$plugin_dir" ]; then
    run_install_operation "back up existing Adapter plugins" mv "$plugin_dir" "${PLUGIN_BACKUP_DIR}/plugins" || return $?
  fi
  if run_install_operation "activate prepared Adapter plugins" mv "$PREPARED_PLUGIN_DIR" "$plugin_dir"; then
    PLUGIN_ACTIVATED=1
    PREPARED_PLUGIN_DIR=""
  else
    rc=$?
    if [ -d "${PLUGIN_BACKUP_DIR}/plugins" ]; then
      if [ ! -e "$plugin_dir" ] && [ ! -L "$plugin_dir" ] && run_install_operation "restore previous Adapter plugins" mv "${PLUGIN_BACKUP_DIR}/plugins" "$plugin_dir"; then
        echo "Previous Adapter plugins restored after activation failure." >&2
      else
        printf 'Previous Adapter plugins retained at %s; inspect the failed activation before retrying.\n' "${PLUGIN_BACKUP_DIR}/plugins" >&2
      fi
    fi
    return "$rc"
  fi
}

validate_public_image_reference() {
  local image="$1" repository="$2"
  # release_profile.py already validates custom/development OCI references.
  # Preserve explicit private-registry and local-build choices in those channels.
  case "${ATI_INSTALL_CHANNEL:-release}" in custom|development) return 0 ;; esac
  case "$image" in
    "ghcr.io/winglight/algo-trader/${repository}:"*|"ghcr.io/winglight/algo-trader/${repository}@sha256:"*)
      ;;
    *)
      echo "Public ${repository} image must come from ghcr.io/winglight/algo-trader: ${image}" >&2
      return 1
      ;;
  esac
}

wait_for_http() {
  local url="$1" tries="${2:-90}"
  while [ "$tries" -gt 0 ]; do
    curl -fsS "$url" >/dev/null 2>&1 && return 0
    sleep 2
    tries=$((tries - 1))
  done
  return 1
}

open_browser() {
  if has_cmd open; then open "$APP_URL" >/dev/null 2>&1 || true
  elif has_cmd xdg-open; then xdg-open "$APP_URL" >/dev/null 2>&1 || true
  fi
}

TRADER_IMAGE_SERVICES=(
  backend
  account-service
  orders-service
  market-data-service
  risk-service
  strategy-spec-service
  audit-service
  screeners-service
  frontend
  broker-runner-service
)

pull_application_images() {
  (cd "$ROOT_DIR" && retry_image_transfer docker compose -f docker-compose.yml pull "${TRADER_IMAGE_SERVICES[@]}")
}

require_local_application_images() {
  local service local_image image_key
  for service in "${TRADER_IMAGE_SERVICES[@]}"; do
    image_key="$(printf '%s_IMAGE' "$service" | tr '[:lower:]-' '[:upper:]_')"
    if [ "$service" = broker-runner-service ]; then image_key=BROKER_RUNNER_IMAGE; fi
    local_image="${!image_key}"
    if [ "$service" = frontend ]; then local_image="$1"; fi
    if ! docker image inspect "$local_image" >/dev/null; then
      echo "Required local Trader image is missing: $local_image" >&2
      return 1
    fi
  done
}

backup_database_for_update() {
  local backup_root backup_dir dump_tmp dump_file compose_file middle_env container_id dump_bytes
  [ "$UPDATE_MODE" = "1" ] || return 0
  compose_file="${MIDDLE_DIR}/docker-compose.yml"
  middle_env="${MIDDLE_DIR}/.env"
  [ -f "$middle_env" ] || {
    echo "Update mode requires the existing middle/.env file." >&2
    return 1
  }
  container_id="$(docker compose --env-file "$middle_env" -f "$compose_file" ps -q mariadb)"
  [ -n "$container_id" ] || {
    echo "Update mode requires the existing MariaDB container to be running." >&2
    return 1
  }
  backup_root="${ATI_BACKUP_DIR:-${ROOT_DIR%/}-backups}"
  backup_dir="${backup_root}/update-$(date -u +%Y%m%dT%H%M%SZ)"
  mkdir -p "$backup_dir"
  chmod 700 "$backup_root" "$backup_dir"
  dump_tmp="${backup_dir}/all-databases.sql.gz.partial"
  dump_file="${backup_dir}/all-databases.sql.gz"
  echo "Backing up MariaDB with gzip compression before the container update..."
  # Keep pipefail active even when called in a conditional: a truncated dump
  # can be a valid gzip stream and must never receive BACKUP_COMPLETE.
  if ! (set -o pipefail; printf '%s\n' "$MARIADB_PASSWORD" | docker compose --env-file "$middle_env" -f "$compose_file" exec -T mariadb sh -c \
    'IFS= read -r MYSQL_PWD; export MYSQL_PWD; exec mariadb-dump -uroot -h 127.0.0.1 --all-databases --single-transaction --routines --events --triggers' | gzip -1 >"$dump_tmp"); then
    rm -f "$dump_tmp"
    echo "MariaDB backup failed; application startup aborted. Check available disk space and the dump error above." >&2
    return 1
  fi
  if ! dump_bytes="$(set -o pipefail; gzip -dc "$dump_tmp" | wc -c)" || [ "$dump_bytes" -eq 0 ]; then
    rm -f "$dump_tmp"
    echo "MariaDB backup was empty or invalid; application startup aborted." >&2
    return 1
  fi
  mv "$dump_tmp" "$dump_file"
  chmod 600 "$dump_file"
  docker compose --env-file "$middle_env" -f "$compose_file" config >"${backup_dir}/compose-config.yml"
  chmod 600 "${backup_dir}/compose-config.yml"
  printf '%s\n' "$dump_file" >"${backup_dir}/BACKUP_COMPLETE"
  chmod 600 "${backup_dir}/BACKUP_COMPLETE"
  echo "Database backup completed: ${dump_file}"
}

if [ -z "$COMPONENTS" ]; then
  COMPONENTS="${PREVIOUS_COMPONENTS:-all}"
  if [ "$NON_INTERACTIVE" = 0 ]; then
    defaults="$(printf '%s' "$COMPONENTS" | sed -e 's/all/1,2/g' -e 's/trading/1/g' -e 's/research/2/g' -e 's/agent/3/g')"
    echo 'Choose components / 选择安装组件（可单独安装，也可多选）:'
    echo '  1) ATI交易系统交易端 / Trading console'
    echo '  2) 本地回测环境 / Local backtesting'
    echo '  3) 本地 Agent (Codex / Claude Code；自动构建容器、登录引导、连接与启动)'
    printf 'Enter numbers separated by commas / 输入编号，逗号分隔 [%s]: ' "$defaults"
    read -r choice
    choice="${choice:-$defaults}"
    COMPONENTS="${choice//1/trading}"; COMPONENTS="${COMPONENTS//2/research}"; COMPONENTS="${COMPONENTS//3/agent}"
  fi
fi
COMPONENTS="$(ati_normalize_components "$COMPONENTS")" || exit 2
case "$AGENT_PROVIDER" in ''|codex|claude) ;; *) echo 'Invalid --agent-provider; use codex or claude.' >&2; exit 2 ;; esac
echo "Selected components: $COMPONENTS (previous: ${PREVIOUS_COMPONENTS:-none}). Existing other components are retained, not stopped or removed."
if [ "$DRY_RUN" = 1 ]; then
  echo 'Component plan only: no configuration, credentials, image downloads or containers changed.'
  [ -z "$AGENT_PROVIDER" ] || echo "Selected Agent provider: $AGENT_PROVIDER"
  exit 0
fi
if [ "$UPDATE_MODE" = 1 ] && [ "$NON_INTERACTIVE" = 1 ] && [ "${ATI_ALLOW_UPDATE:-0}" != 1 ]; then
  echo 'Non-interactive update requires ATI_ALLOW_UPDATE=1.' >&2; exit 1
fi
# Resolve an existing shared identity before starting any selected component.
source "$ROOT_DIR/scripts/installer_python.sh"
ati_ensure_installer_python
# Resolve the entire image/source selection before creating identity or config.
if [ -n "$LOCAL_IMAGE_TAG" ]; then
  export ATI_INSTALL_CHANNEL=custom ATI_UPDATE_IMAGE_TAG="$LOCAL_IMAGE_TAG"
fi
source "$ROOT_DIR/scripts/release_profile.sh"
ati_load_deployment_profile "$ROOT_DIR"
ATI_ENVIRONMENT_DIR="$(python3 "$ROOT_DIR/scripts/agent_installation.py" environment --root "$ROOT_DIR" --requested-state "$ATI_REQUESTED_ENVIRONMENT_DIR")"
export ATI_ENVIRONMENT_DIR
ATI_CLOUD_GATEWAY_URL="$(python3 "$ROOT_DIR/scripts/agent_installation.py" gateway --root "$ROOT_DIR")"
export ATI_CLOUD_GATEWAY_URL
# One component selection is enough to request Agent setup and its Studio link.
if [ "$STUDIO_CONNECT" = auto ] && ati_component_has "$COMPONENTS" agent; then STUDIO_CONNECT=1; fi
if [ "$STUDIO_CONNECT" = auto ] && [ "$NON_INTERACTIVE" = 0 ] && ati_component_has "$COMPONENTS" research; then
  printf 'Connect local backtesting to Studio / 连接 Studio 用于网页回测? [y/N]: '
  read -r connect_choice
  case "$connect_choice" in y|Y|yes|YES) STUDIO_CONNECT=1 ;; ''|n|N|no|NO) STUDIO_CONNECT=0 ;; *) echo 'Invalid Studio connection selection.' >&2; exit 2 ;; esac
fi
install_selected_agent() {
  if ati_component_has "$COMPONENTS" agent; then
    ensure_docker
    local agent_args=(install)
    [ -z "$AGENT_PROVIDER" ] || agent_args+=(--provider "$AGENT_PROVIDER")
    [ "$STUDIO_CONNECT" != 0 ] || agent_args+=(--no-connect)
    [ "$NON_INTERACTIVE" = 0 ] || agent_args+=(--non-interactive)
    bash "$ROOT_DIR/scripts/install_agent.sh" "${agent_args[@]}"
    ati_record_component "$ROOT_DIR" agent "$(ati_detect_components "$ROOT_DIR" "$ATI_ENVIRONMENT_DIR")"
  fi
}
if ! ati_component_has "$COMPONENTS" trading; then
  if ati_component_has "$COMPONENTS" research; then
    ensure_docker
    bash "$ROOT_DIR/scripts/install_local_tools.sh" install
    ati_record_component "$ROOT_DIR" research "$PREVIOUS_COMPONENTS"
    # Selecting research + Agent makes the shared Studio connection explicit.
    research_connect="$STUDIO_CONNECT"
    if [ "$research_connect" = auto ] && ati_component_has "$COMPONENTS" agent; then research_connect=1; fi
    ati_install_studio_connectors "$ROOT_DIR" research "$research_connect"
  fi
  install_selected_agent
  exit 0
fi
ensure_docker
if [ "$UPDATE_MODE" = 1 ]; then check_update_storage "$ROOT_DIR"; fi
mkdir -p "$ATI_ENVIRONMENT_DIR/trading"
touch "$ATI_ENVIRONMENT_DIR/trading-enabled"
has_cmd curl || { echo "curl is required." >&2; exit 1; }
has_cmd tar || { echo "tar is required." >&2; exit 1; }

ROOT_BASE="${ROOT_DIR}/.env"
MIDDLE_BASE="${MIDDLE_DIR}/.env"
[ -f "$ROOT_BASE" ] || ROOT_BASE="${ROOT_DIR}/.env.example"
[ -f "$MIDDLE_BASE" ] || MIDDLE_BASE="${MIDDLE_DIR}/.env.example"

IB_MODE="$(current_or_example "$ROOT_BASE" "${ROOT_DIR}/.env.example" BROKER_RUNNER_IB_ENVIRONMENT)"
IB_MODE="${IB_MODE:-paper}"
case "$IB_MODE" in
  paper) IB_PORT=4004 ;;
  live) IB_PORT=4003 ;;
  *) echo "Invalid persisted IB account mode: $IB_MODE" >&2; exit 1 ;;
esac
CURRENT_IB_USER="$(current_or_example "${MIDDLE_DIR}/.env" "${MIDDLE_DIR}/.env.example" TWS_USERID)"
CURRENT_IB_PASSWORD="$(current_or_example "${MIDDLE_DIR}/.env" "${MIDDLE_DIR}/.env.example" TWS_PASSWORD)"
CURRENT_IB_VNC="$(current_or_example "${MIDDLE_DIR}/.env" "${MIDDLE_DIR}/.env.example" VNC_SERVER_PASSWORD)"
CURRENT_ALPACA_KEY="$(current_or_example "${ROOT_DIR}/.env" "${ROOT_DIR}/.env.example" BROKER_RUNNER_ALPACA_API_KEY_ID)"
CURRENT_ALPACA_SECRET="$(current_or_example "${ROOT_DIR}/.env" "${ROOT_DIR}/.env.example" BROKER_RUNNER_ALPACA_SECRET_KEY)"
CURRENT_OKX_KEY="$(current_or_example "${ROOT_DIR}/.env" "${ROOT_DIR}/.env.example" BROKER_RUNNER_CCXT_CRYPTO_API_KEY)"
CURRENT_OKX_SECRET="$(current_or_example "${ROOT_DIR}/.env" "${ROOT_DIR}/.env.example" BROKER_RUNNER_CCXT_CRYPTO_SECRET)"
CURRENT_OKX_PASSPHRASE="$(current_or_example "${ROOT_DIR}/.env" "${ROOT_DIR}/.env.example" BROKER_RUNNER_CCXT_CRYPTO_PASSPHRASE)"
CURRENT_PROJECTX_MODE="$(current_or_example "${ROOT_DIR}/.env" "${ROOT_DIR}/.env.example" BROKER_RUNNER_PROJECTX_EXECUTION_MODE)"
CURRENT_PROJECTX_API_BASE_URL="$(current_or_example "${ROOT_DIR}/.env" "${ROOT_DIR}/.env.example" BROKER_RUNNER_PROJECTX_API_BASE_URL)"
CURRENT_PROJECTX_USERNAME="$(current_or_example "${ROOT_DIR}/.env" "${ROOT_DIR}/.env.example" BROKER_RUNNER_PROJECTX_USERNAME)"
CURRENT_PROJECTX_API_KEY="$(current_or_example "${ROOT_DIR}/.env" "${ROOT_DIR}/.env.example" BROKER_RUNNER_PROJECTX_API_KEY)"
CURRENT_PROJECTX_ACCOUNT="$(current_or_example "${ROOT_DIR}/.env" "${ROOT_DIR}/.env.example" BROKER_RUNNER_PROJECTX_ACCOUNT)"
[ "$CURRENT_PROJECTX_ACCOUNT" != "TOPSTEP-DRYRUN-50K" ] || CURRENT_PROJECTX_ACCOUNT=""
CURRENT_ADMIN_USERNAME="$(read_env_value "${ROOT_DIR}/.env" ADMIN_USERNAME)"
CURRENT_ADMIN_USERNAME="${CURRENT_ADMIN_USERNAME:-ati-local-user}"

REDIS_PASSWORD="$(resolve_managed_secret "${MIDDLE_DIR}/.env" REDIS_PASSWORD "$REDIS_PASSWORD_FILE" "Redis password")"
REDIS_VOLUME_NAME="$(resolve_redis_volume_name)"
case "$REDIS_VOLUME_NAME" in
  ''|*[!a-zA-Z0-9_.-]*)
    echo "Redis volume name contains unsupported characters: ${REDIS_VOLUME_NAME:-<empty>}" >&2
    exit 2
    ;;
esac
MARIADB_PASSWORD="$(resolve_managed_secret "${MIDDLE_DIR}/.env" MARIADB_PASSWORD "$MARIADB_PASSWORD_FILE" "MariaDB password")"
ADMIN_PASSWORD="$(resolve_managed_secret "${ROOT_DIR}/.env" ADMIN_PASSWORD "$ADMIN_PASSWORD_FILE" "ATI web password")"

if [ "$NON_INTERACTIVE" = "1" ]; then
  if [ -z "$ENABLED_ADAPTERS" ]; then ENABLED_ADAPTERS="$(read_env_value "${ROOT_DIR}/.env" BROKER_RUNNER_ENABLED_ADAPTERS)"; fi
  if [ -z "$INITIAL_ADAPTER" ]; then INITIAL_ADAPTER="$(read_env_value "${ROOT_DIR}/.env" BROKER_RUNNER_DEFAULT_ADAPTER_ID)"; fi
  [ -n "$ENABLED_ADAPTERS" ] || { echo "--enabled-adapters is required for a new non-interactive install." >&2; exit 2; }
  [ -n "$INITIAL_ADAPTER" ] || { echo "--initial-adapter is required for a new non-interactive install." >&2; exit 2; }
else
  choose_interactive_adapters
  choose_interactive_initial
fi
validate_enabled_adapters "$ENABLED_ADAPTERS"
validate_initial_adapter "$ENABLED_ADAPTERS" "$INITIAL_ADAPTER"

IB_USER="$CURRENT_IB_USER"; IB_PASSWORD="$CURRENT_IB_PASSWORD"; IB_VNC="$CURRENT_IB_VNC"
if contains_profile "$ENABLED_ADAPTERS" ibkr_paper; then
  if [ "$NON_INTERACTIVE" = "1" ]; then
    IB_USER="$(configured_existing_or_file "$CURRENT_IB_USER" "$IBKR_USERNAME_FILE" "IBKR username")"
  elif [ -n "$IBKR_USERNAME_FILE" ]; then
    IB_USER="$(read_secret_file "$IBKR_USERNAME_FILE" "IBKR username")"
  else
    IB_USER="$(prompt_masked_value "IBKR Paper username" "$CURRENT_IB_USER")"
  fi
  IB_PASSWORD="$(resolve_secret "$CURRENT_IB_PASSWORD" "$IBKR_PASSWORD_FILE" "IBKR password" "IBKR Paper password")"
  IB_VNC="$(resolve_managed_secret "${MIDDLE_DIR}/.env" VNC_SERVER_PASSWORD "$IBKR_VNC_PASSWORD_FILE" "IB Gateway VNC password")"
fi

ALPACA_KEY="$CURRENT_ALPACA_KEY"; ALPACA_SECRET="$CURRENT_ALPACA_SECRET"
ALPACA_DATA_FEED="${ALPACA_DATA_FEED:-$(current_or_example "${ROOT_DIR}/.env" "${ROOT_DIR}/.env.example" BROKER_RUNNER_ALPACA_DATA_FEED)}"
ALPACA_DATA_FEED="${ALPACA_DATA_FEED:-iex}"
if contains_profile "$ENABLED_ADAPTERS" alpaca_paper; then
  if [ "$NON_INTERACTIVE" = "1" ]; then
    ALPACA_KEY="$(configured_existing_or_file "$CURRENT_ALPACA_KEY" "$ALPACA_API_KEY_ID_FILE" "Alpaca API key ID")"
  elif [ -n "$ALPACA_API_KEY_ID_FILE" ]; then
    ALPACA_KEY="$(read_secret_file "$ALPACA_API_KEY_ID_FILE" "Alpaca API key ID")"
  else
    ALPACA_KEY="$(prompt_masked_value "Alpaca Paper API key ID" "$CURRENT_ALPACA_KEY")"
  fi
  ALPACA_SECRET="$(resolve_secret "$CURRENT_ALPACA_SECRET" "$ALPACA_SECRET_KEY_FILE" "Alpaca secret key" "Alpaca Paper secret key")"
  if [ "$NON_INTERACTIVE" = "0" ]; then
    ALPACA_DATA_FEED="$(prompt_value "Alpaca market data feed (iex/sip)" "$ALPACA_DATA_FEED" 0)"
  fi
fi
case "$ALPACA_DATA_FEED" in iex|sip) ;; *) echo "Alpaca data feed must be iex or sip." >&2; exit 2 ;; esac

OKX_KEY="$CURRENT_OKX_KEY"; OKX_SECRET="$CURRENT_OKX_SECRET"; OKX_PASSPHRASE="$CURRENT_OKX_PASSPHRASE"
if contains_profile "$ENABLED_ADAPTERS" ccxt_crypto; then
  if [ "$NON_INTERACTIVE" = "1" ]; then
    OKX_KEY="$(configured_existing_or_file "$CURRENT_OKX_KEY" "$OKX_API_KEY_FILE" "OKX Demo API key")"
  elif [ -n "$OKX_API_KEY_FILE" ]; then
    OKX_KEY="$(read_secret_file "$OKX_API_KEY_FILE" "OKX Demo API key")"
  else
    OKX_KEY="$(prompt_masked_value "OKX Demo API key" "$CURRENT_OKX_KEY")"
  fi
  OKX_SECRET="$(resolve_secret "$CURRENT_OKX_SECRET" "$OKX_SECRET_KEY_FILE" "OKX Demo secret key" "OKX Demo secret key")"
  OKX_PASSPHRASE="$(resolve_secret "$CURRENT_OKX_PASSPHRASE" "$OKX_PASSPHRASE_FILE" "OKX Demo passphrase" "OKX Demo passphrase")"
fi

PROJECTX_MODE="${PROJECTX_MODE:-${CURRENT_PROJECTX_MODE:-dry_run}}"
PROJECTX_API_BASE_URL="${PROJECTX_API_BASE_URL:-$CURRENT_PROJECTX_API_BASE_URL}"
PROJECTX_USERNAME=""; PROJECTX_API_KEY=""; PROJECTX_ACCOUNT="TOPSTEP-DRYRUN-50K"
if contains_profile "$ENABLED_ADAPTERS" projectx_topstep; then
  if [ "$NON_INTERACTIVE" = "0" ]; then
    PROJECTX_MODE="$(prompt_value "ProjectX mode (dry_run/read_only)" "$PROJECTX_MODE" 0)"
  fi
  case "$PROJECTX_MODE" in
    dry_run) ;;
    read_only)
      if [ "$NON_INTERACTIVE" = "0" ]; then
        PROJECTX_API_BASE_URL="$(prompt_value "ProjectX API base URL (HTTPS)" "$PROJECTX_API_BASE_URL" 0)"
      fi
      case "$PROJECTX_API_BASE_URL" in
        https://*) ;;
        *) echo "ProjectX read_only requires an HTTPS --projectx-api-base-url." >&2; exit 2 ;;
      esac
      if [ "$NON_INTERACTIVE" = "1" ]; then
        PROJECTX_USERNAME="$(configured_existing_or_file "$CURRENT_PROJECTX_USERNAME" "$PROJECTX_USERNAME_FILE" "ProjectX username")"
        PROJECTX_ACCOUNT="$(configured_existing_or_file "$CURRENT_PROJECTX_ACCOUNT" "$PROJECTX_ACCOUNT_FILE" "ProjectX account")"
      else
        if [ -n "$PROJECTX_USERNAME_FILE" ]; then PROJECTX_USERNAME="$(read_secret_file "$PROJECTX_USERNAME_FILE" "ProjectX username")"; else PROJECTX_USERNAME="$(prompt_masked_value "ProjectX username" "$CURRENT_PROJECTX_USERNAME")"; fi
        if [ -n "$PROJECTX_ACCOUNT_FILE" ]; then PROJECTX_ACCOUNT="$(read_secret_file "$PROJECTX_ACCOUNT_FILE" "ProjectX account")"; else PROJECTX_ACCOUNT="$(prompt_masked_value "ProjectX account" "$CURRENT_PROJECTX_ACCOUNT")"; fi
      fi
      PROJECTX_API_KEY="$(resolve_secret "$CURRENT_PROJECTX_API_KEY" "$PROJECTX_API_KEY_FILE" "ProjectX API key" "ProjectX API key")"
      ;;
    provider_api)
      echo "ProjectX provider_api is not available through the public installer; choose dry_run or read_only." >&2
      exit 2
      ;;
    *) echo "ProjectX mode must be dry_run or read_only." >&2; exit 2 ;;
  esac
else
  PROJECTX_MODE="dry_run"
  PROJECTX_API_BASE_URL=""
  PROJECTX_USERNAME=""
  PROJECTX_API_KEY=""
  PROJECTX_ACCOUNT="TOPSTEP-DRYRUN-50K"
fi

echo "Configuration summary:"
echo "  Enabled adapters: ${ENABLED_ADAPTERS}"
echo "  Initial adapter: ${INITIAL_ADAPTER}"
if contains_profile "$ENABLED_ADAPTERS" ibkr_paper; then echo "  IB Gateway: enabled"; else echo "  IB Gateway: disabled"; fi
if contains_profile "$ENABLED_ADAPTERS" alpaca_paper; then echo "  Alpaca feed: ${ALPACA_DATA_FEED}"; fi
if contains_profile "$ENABLED_ADAPTERS" ccxt_crypto; then echo "  OKX Demo Spot + USDT Perpetual: enabled with isolated targets and fixed perpetual policy"; fi
if contains_profile "$ENABLED_ADAPTERS" projectx_topstep; then echo "  ProjectX / Topstep: ${PROJECTX_MODE} (provider mutation and live execution disabled)"; fi
if [ "$ENABLED_ADAPTERS" = "sim" ]; then
  echo "  Adapter credentials: not required"
else
  echo "  Adapter credentials: configured (values hidden)"
fi
echo "  Service passwords: generated automatically or preserved from the existing configuration"
echo "  Environment file permissions: 0600"
if [ -f "${ROOT_DIR}/.env" ]; then echo "  Redis active selection will be updated to the selected initial adapter."; fi
if [ "$UPDATE_MODE" = "1" ]; then
  echo "  Deployment: ${ATI_INSTALL_CHANNEL}; ${ATI_DEPLOYMENT_PROFILE_ID} (GHCR)"
fi
if [ "$NON_INTERACTIVE" = "1" ] && [ "$UPDATE_MODE" = "1" ] && [ "${ATI_ALLOW_UPDATE:-0}" != "1" ]; then
  echo "Non-interactive update requires ATI_ALLOW_UPDATE=1." >&2
  exit 1
fi
CONFIRM_PROMPT="Continue installation?"
CONFIRM_DEFAULT=no
if [ "$UPDATE_MODE" = "1" ]; then
  echo "Update actions:"
  echo "  1. Back up MariaDB before changing the running installation."
  echo "  2. Pull the latest GHCR container images."
  echo "  3. Install only the selected Adapter plugins into persistent local storage."
  echo "  4. Recreate the local containers with the updated images and plugins."
  CONFIRM_PROMPT="Proceed with the MariaDB backup, plugin installation, and container update?"
  CONFIRM_DEFAULT=yes
fi
if [ "$NON_INTERACTIVE" = "0" ] && ! prompt_yes_no "$CONFIRM_PROMPT" "$CONFIRM_DEFAULT"; then
  echo "Installation cancelled; no configuration was changed."
  exit 0
fi

ROOT_CANDIDATE="$(mktemp "${ROOT_DIR}/.env.candidate.XXXXXX")"
MIDDLE_CANDIDATE="$(mktemp "${MIDDLE_DIR}/.env.candidate.XXXXXX")"
SCREENERS_ENV="${ROOT_DIR}/config/screeners_service.env"
SCREENERS_BASE="$SCREENERS_ENV"
[ -f "$SCREENERS_BASE" ] || SCREENERS_BASE="${ROOT_DIR}/config/screeners_service.env.example"
SCREENERS_CANDIDATE="$(mktemp "${ROOT_DIR}/config/screeners_service.env.candidate.XXXXXX")"
chmod 600 "$ROOT_CANDIDATE" "$MIDDLE_CANDIDATE" "$SCREENERS_CANDIDATE"
cp "$ROOT_BASE" "$ROOT_CANDIDATE"
cp "$MIDDLE_BASE" "$MIDDLE_CANDIDATE"
cp "$SCREENERS_BASE" "$SCREENERS_CANDIDATE"
if [ -n "$LOCAL_IMAGE_TAG" ]; then
  env_set "$ROOT_CANDIDATE" ATI_IMAGE_TAG "$LOCAL_IMAGE_TAG"
else
  env_set "$ROOT_CANDIDATE" ATI_IMAGE_TAG "$ATI_RUNTIME_IMAGE_TAG"
fi
for image_key in BACKEND_IMAGE BROKER_RUNNER_IMAGE FRONTEND_IMAGE ACCOUNT_SERVICE_IMAGE ORDERS_SERVICE_IMAGE MARKET_DATA_SERVICE_IMAGE RISK_SERVICE_IMAGE STRATEGY_SPEC_SERVICE_IMAGE AUDIT_SERVICE_IMAGE SCREENERS_SERVICE_IMAGE; do
  env_set "$ROOT_CANDIDATE" "$image_key" "${!image_key}"
done
env_set "$ROOT_CANDIDATE" ATI_DEPLOYMENT_PROFILE_ID "$ATI_DEPLOYMENT_PROFILE_ID"
env_set "$ROOT_CANDIDATE" ATI_DEPLOYMENT_PROFILE_SHA256 "$ATI_DEPLOYMENT_PROFILE_RESOLVED_SHA256"
cleanup_candidates() {
  local rc=0
  run_install_operation "remove temporary environment candidates" rm -f "${ROOT_CANDIDATE:-}" "${MIDDLE_CANDIDATE:-}" "${SCREENERS_CANDIDATE:-}" || rc=$?
  if [ -n "${PREPARED_PLUGIN_DIR:-}" ] && [ -e "$PREPARED_PLUGIN_DIR" ]; then
    run_install_operation "remove temporary Adapter plugins at ${PREPARED_PLUGIN_DIR}" rm -rf "$PREPARED_PLUGIN_DIR" || rc=$?
  fi
  if [ -n "${PREPARED_PLUGIN_BUILD_DIR:-}" ] && [ -e "$PREPARED_PLUGIN_BUILD_DIR" ]; then
    run_install_operation "remove temporary Adapter build at ${PREPARED_PLUGIN_BUILD_DIR}" rm -rf "$PREPARED_PLUGIN_BUILD_DIR" || rc=$?
  fi
  return "$rc"
}

JWT_SECRET="$(read_env_value "$ROOT_CANDIDATE" JWT_SECRET)"
if placeholder_or_empty "$JWT_SECRET"; then JWT_SECRET="$(generate_secret)"; fi
BROKER_ADMIN_TOKEN="$(read_env_value "$ROOT_CANDIDATE" BROKER_RUNNER_ADMIN_TOKEN)"
if placeholder_or_empty "$BROKER_ADMIN_TOKEN"; then BROKER_ADMIN_TOKEN="$(generate_secret)"; fi
SCREENERS_GATEWAY_SHARED_SECRET="$(read_env_value "$SCREENERS_CANDIDATE" SCREENERS_GATEWAY_SHARED_SECRET)"
if placeholder_or_empty "$SCREENERS_GATEWAY_SHARED_SECRET"; then SCREENERS_GATEWAY_SHARED_SECRET="$(generate_secret)"; fi

env_set "$SCREENERS_CANDIDATE" SCREENERS_ADMIN_PREVIEW_ENABLED true
env_set_quoted "$SCREENERS_CANDIDATE" SCREENERS_GATEWAY_SHARED_SECRET "$SCREENERS_GATEWAY_SHARED_SECRET"

env_set_quoted "$MIDDLE_CANDIDATE" REDIS_PASSWORD "$REDIS_PASSWORD"
env_set "$MIDDLE_CANDIDATE" ATI_REDIS_VOLUME_NAME "$REDIS_VOLUME_NAME"
env_set "$MIDDLE_CANDIDATE" MARIADB_DATABASE algo_trader
env_set "$MIDDLE_CANDIDATE" MARIADB_USER algo_trader
env_set_quoted "$MIDDLE_CANDIDATE" MARIADB_PASSWORD "$MARIADB_PASSWORD"
env_set_quoted "$MIDDLE_CANDIDATE" TWS_USERID "$IB_USER"
env_set_quoted "$MIDDLE_CANDIDATE" TWS_PASSWORD "$IB_PASSWORD"
env_set_quoted "$MIDDLE_CANDIDATE" VNC_SERVER_PASSWORD "$IB_VNC"
env_set "$MIDDLE_CANDIDATE" ATI_IB_TRADING_MODE "$IB_MODE"
env_set "$MIDDLE_CANDIDATE" ATI_IB_API_PORT "$IB_PORT"

env_set_quoted "$ROOT_CANDIDATE" REDIS_URL "redis://:${REDIS_PASSWORD}@redis:6379/0"
env_set "$ROOT_CANDIDATE" ATI_REDIS_VOLUME_NAME "$REDIS_VOLUME_NAME"
env_set_quoted "$ROOT_CANDIDATE" BACKTEST_REDIS_URL "redis://:${REDIS_PASSWORD}@redis:6379/8"
env_set_quoted "$ROOT_CANDIDATE" MARIADB_URL "mariadb://algo_trader:${MARIADB_PASSWORD}@mariadb:3306/algo_trader"
env_set_quoted "$ROOT_CANDIDATE" BACKTEST_MARIADB_URL "mariadb://algo_trader_backtest:${MARIADB_PASSWORD}@mariadb:3306/algo_trader_backtest"
env_set_quoted "$ROOT_CANDIDATE" ADMIN_USERNAME "$CURRENT_ADMIN_USERNAME"
env_set_quoted "$ROOT_CANDIDATE" ADMIN_PASSWORD "$ADMIN_PASSWORD"
env_set_quoted "$ROOT_CANDIDATE" JWT_SECRET "$JWT_SECRET"
env_set_quoted "$ROOT_CANDIDATE" BROKER_RUNNER_ADMIN_TOKEN "$BROKER_ADMIN_TOKEN"
env_set "$ROOT_CANDIDATE" ALLOW_ANONYMOUS_ACCESS false
env_set "$ROOT_CANDIDATE" VITE_ALLOW_ANONYMOUS_ACCESS false
env_set "$ROOT_CANDIDATE" ATI_NETWORK_NAME "${ATI_NETWORK_NAME:-$(read_env_value "$ROOT_CANDIDATE" ATI_NETWORK_NAME)}"
# The installed services read private files and write data owned by the installer user.
ATI_RUNTIME_USER="${ATI_RUNTIME_USER:-$(read_env_value "$ROOT_CANDIDATE" ATI_RUNTIME_USER)}"
if [[ -z "${ATI_RUNTIME_USER:-}" && "$(id -u)" != 0 ]]; then
  ATI_RUNTIME_USER="$(id -u):$(id -g)"
fi
if [[ -n "${ATI_RUNTIME_USER:-}" ]]; then
  env_set "$ROOT_CANDIDATE" ATI_RUNTIME_USER "$ATI_RUNTIME_USER"
fi
env_set "$ROOT_CANDIDATE" ATI_CONTAINER_PREFIX "${ATI_CONTAINER_PREFIX:-$(read_env_value "$ROOT_CANDIDATE" ATI_CONTAINER_PREFIX)}"
env_set "$ROOT_CANDIDATE" FRONTEND_PORT "${FRONTEND_PORT:-$(read_env_value "$ROOT_CANDIDATE" FRONTEND_PORT)}"
if [ -z "$APP_URL" ]; then
  APP_URL="http://127.0.0.1:$(read_env_value "$ROOT_CANDIDATE" FRONTEND_PORT)"
fi
env_set "$ROOT_CANDIDATE" ATI_IB_GATEWAY_CONTAINER_NAME "${ATI_IB_GATEWAY_CONTAINER_NAME:-$(read_env_value "$ROOT_CANDIDATE" ATI_IB_GATEWAY_CONTAINER_NAME)}"
if [ -n "${COMPOSE_PROJECT_NAME:-}" ]; then env_set "$ROOT_CANDIDATE" COMPOSE_PROJECT_NAME "$COMPOSE_PROJECT_NAME"; fi
for key in ATI_NETWORK_NAME ATI_IB_GATEWAY_CONTAINER_NAME; do
  env_set "$MIDDLE_CANDIDATE" "$key" "$(read_env_value "$ROOT_CANDIDATE" "$key")"
done
if [ -n "$(read_env_value "$ROOT_CANDIDATE" COMPOSE_PROJECT_NAME)" ]; then
  env_set "$MIDDLE_CANDIDATE" COMPOSE_PROJECT_NAME "$(read_env_value "$ROOT_CANDIDATE" COMPOSE_PROJECT_NAME)"
fi
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROFILE_REGISTRY_ENABLED true
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_DATABASE_PROFILE_REGISTRY_ENABLED true
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CONTROLLED_PROFILES_ENABLED "$(contains_profile "$ENABLED_ADAPTERS" projectx_topstep && echo true || echo false)"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_ENABLED_ADAPTERS "$ENABLED_ADAPTERS"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_DEFAULT_ADAPTER_ID "$INITIAL_ADAPTER"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_ACTIVE_ADAPTER_REDIS_KEY broker_runner:active_adapter_id
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_IBKR_PAPER_PROVIDER "$(contains_profile "$ENABLED_ADAPTERS" ibkr_paper && echo package || echo core)"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PLUGIN_PATH /app/data/broker-plugins
env_set "$ROOT_CANDIDATE" BROKER_ADAPTER_SWITCH_ENABLED false
env_set "$ROOT_CANDIDATE" BROKER_ADAPTER_SWITCH_GATE_ENABLED true
env_set "$ROOT_CANDIDATE" BROKER_ADAPTER_SWITCH_POSITION_OVERRIDE_ENABLED false
env_set "$ROOT_CANDIDATE" VITE_BROKER_ADAPTER_SWITCH_UI_ENABLED false
if contains_profile "$ENABLED_ADAPTERS" alpaca_paper || contains_profile "$ENABLED_ADAPTERS" ccxt_crypto || contains_profile "$ENABLED_ADAPTERS" projectx_topstep; then
  env_set "$ROOT_CANDIDATE" BROKER_ASSET_CAPABILITY_GATE_ENABLED true
else
  env_set "$ROOT_CANDIDATE" BROKER_ASSET_CAPABILITY_GATE_ENABLED false
fi
env_set_quoted "$ROOT_CANDIDATE" BROKER_RUNNER_ALPACA_API_KEY_ID "$ALPACA_KEY"
env_set_quoted "$ROOT_CANDIDATE" BROKER_RUNNER_ALPACA_SECRET_KEY "$ALPACA_SECRET"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_ALPACA_DATA_FEED "$ALPACA_DATA_FEED"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_ALPACA_REQUEST_TIMEOUT_SECONDS 15.0
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_ALPACA_RECONCILE_LOOKBACK_HOURS 72
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_ALPACA_MAX_CONCURRENCY 8
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_ALPACA_STREAM_QUEUE_SIZE 512
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_EXCHANGE_ID okx
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_SANDBOX true
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_LIVE false
env_set_quoted "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_API_KEY "$OKX_KEY"
env_set_quoted "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_SECRET "$OKX_SECRET"
env_set_quoted "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_PASSPHRASE "$OKX_PASSPHRASE"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_ALLOWED_SYMBOLS BTC/USDT,ETH/USDT
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_EXECUTION_TARGET_ID okx-spot-demo-paper-1
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_MARKET_DATA_TARGET_ID okx-spot-demo-market-1
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_REST_MAX_CONCURRENCY 4
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_REQUEST_TIMEOUT_MS 30000
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_RECONCILE_INTERVAL_SECONDS 60
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_FULL_RECONCILE_INTERVAL_SECONDS 900
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_CLOCK_SKEW_BLOCK_MS 1000
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_MINIMUM_NOTIONAL 5
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_PERPETUAL_ALLOWED_SYMBOLS BTC/USDT:USDT,ETH/USDT:USDT
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_PERPETUAL_EXECUTION_TARGET_ID okx-perpetual-demo-paper-1
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_PERPETUAL_MARKET_DATA_TARGET_ID okx-perpetual-demo-market-1
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_PERPETUAL_POSITION_MODE ONE_WAY
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_PERPETUAL_MARGIN_MODE ISOLATED
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_CCXT_CRYPTO_PERPETUAL_FIXED_LEVERAGE 2
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_EXECUTION_MODE "$PROJECTX_MODE"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_MARKET_DATA_MODE "$( [ "$PROJECTX_MODE" = "read_only" ] && echo provider_read_only || echo local )"
env_set_quoted "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_ACCOUNT "$PROJECTX_ACCOUNT"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_INITIAL_CASH 50000
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_ALLOWED_ROOTS MNQ
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_DRY_RUN_STATE_PATH logs/projectx_topstep/dry_run_state.json
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_SLIPPAGE_BPS 0.0
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_SEED 20260721
env_set_quoted "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_API_BASE_URL "$PROJECTX_API_BASE_URL"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_RTC_BASE_URL https://rtc.topstepx.com
env_set_quoted "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_USERNAME "$PROJECTX_USERNAME"
env_set_quoted "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_API_KEY "$PROJECTX_API_KEY"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_ACTIVE_CONTRACT_ID ""
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_LIVE false
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_REQUEST_TIMEOUT_SECONDS 15.0
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_RECONCILE_INTERVAL_SECONDS 60
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_FULL_RECONCILE_INTERVAL_SECONDS 900
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_PROVIDER_API_ACTIVATION_ENABLED false
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_LOCAL_PERSONAL_DEVICE_ATTESTED false
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_PROJECTX_REMOTE_EXECUTION false
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_IB_GATEWAY_HOST ib-gateway
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_IB_ENVIRONMENT "$IB_MODE"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_IB_GATEWAY_PORT "$IB_PORT"
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_IB_CLIENT_ID 40
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_IB_READ_ONLY false
env_set "$ROOT_CANDIDATE" MARKET_DATA_IB_RESTART_URL ""
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_URL http://broker-runner-service:8115
env_set "$ROOT_CANDIDATE" ACCOUNT_BROKER_RUNNER_URL http://broker-runner-service:8115
env_set "$ROOT_CANDIDATE" ORDERS_BROKER_RUNNER_URL http://broker-runner-service:8115
env_set "$ROOT_CANDIDATE" MARKET_DATA_BROKER_RUNNER_URL http://broker-runner-service:8115
env_set "$ROOT_CANDIDATE" SERVICE_WATCHDOG_URL ""
env_set "$ROOT_CANDIDATE" SERVICE_WATCHDOG_ENABLED 0
env_set "$ROOT_CANDIDATE" BACKEND_WATCHDOG_ENABLED 0
env_set "$ROOT_CANDIDATE" APP_DOCS_URL ""
env_set "$ROOT_CANDIDATE" APP_REDOC_URL ""
env_set "$ROOT_CANDIDATE" APP_OPENAPI_URL ""
tag="$(read_env_value "$ROOT_CANDIDATE" ATI_IMAGE_TAG)"; tag="${tag:-latest}"
backend_image="$BACKEND_IMAGE"
broker_runner_image="$BROKER_RUNNER_IMAGE"
frontend_image="$FRONTEND_IMAGE"
validate_public_image_reference "$backend_image" backend
validate_public_image_reference "$broker_runner_image" broker-runner-service
validate_public_image_reference "$frontend_image" frontend
env_set "$ROOT_CANDIDATE" BROKER_RUNNER_IMAGE "$broker_runner_image"
env_set "$ROOT_CANDIDATE" FRONTEND_IMAGE "$frontend_image"
if [ -n "$LOCAL_IMAGE_TAG" ]; then
  require_local_application_images "$frontend_image"
else
  echo "Pulling the official Backend image: ${backend_image}"
  retry_image_transfer docker pull "$backend_image"
  echo "Pulling the official Broker Runner base image: ${broker_runner_image}"
  retry_image_transfer docker pull "$broker_runner_image"
fi
backend_app_version="$(docker image inspect --format '{{range .Config.Env}}{{println .}}{{end}}' "$backend_image" | awk -F= '$1 == "APP_VERSION" { sub(/^[^=]*=/, ""); print; exit }')"
[ -n "$backend_app_version" ] || { echo "Backend image does not declare APP_VERSION: ${backend_image}" >&2; exit 1; }
env_set "$ROOT_CANDIDATE" APP_VERSION "$backend_app_version"
prepare_selected_adapter_plugins "$broker_runner_image"
validate_candidates "$ROOT_CANDIDATE" "$MIDDLE_CANDIDATE" "$broker_runner_image" "$PREPARED_PLUGIN_DIR"

echo "Validated configuration changes:"
for key in BROKER_RUNNER_ENABLED_ADAPTERS BROKER_RUNNER_DEFAULT_ADAPTER_ID BROKER_RUNNER_PROFILE_REGISTRY_ENABLED BROKER_RUNNER_CONTROLLED_PROFILES_ENABLED BROKER_RUNNER_IBKR_PAPER_PROVIDER BROKER_RUNNER_PLUGIN_PATH BROKER_ADAPTER_SWITCH_ENABLED BROKER_ASSET_CAPABILITY_GATE_ENABLED VITE_BROKER_ADAPTER_SWITCH_UI_ENABLED BROKER_RUNNER_PROJECTX_EXECUTION_MODE BROKER_RUNNER_PROJECTX_MARKET_DATA_MODE BROKER_RUNNER_IMAGE FRONTEND_IMAGE; do
  echo "  ${key}=$(read_env_value "$ROOT_CANDIDATE" "$key")"
done
echo "  credential fields=<redacted>"

if [ "$DRY_RUN" = "1" ]; then
  echo "Dry run completed; no configuration or containers were changed."
  exit 0
fi

[ -s "${ROOT_DIR}/algo_trader.sql" ] && [ -s "${ROOT_DIR}/scripts/report_archive_schema_check.sql" ] || {
  echo "Required installer schema assets are missing; application update aborted." >&2
  exit 1
}
ensure_shared_network "$(read_env_value "$ROOT_CANDIDATE" ATI_NETWORK_NAME)"
ATI_AGENT_BRIDGE_VOLUME="$(python3 "$ROOT_DIR/scripts/agent_installation.py" bridge-volume --root "$ROOT_DIR")"
export ATI_AGENT_BRIDGE_VOLUME
env_set "$ROOT_CANDIDATE" ATI_AGENT_BRIDGE_VOLUME "$ATI_AGENT_BRIDGE_VOLUME"
env_set_quoted "$ROOT_CANDIDATE" ATI_ENVIRONMENT_DIR "$ATI_ENVIRONMENT_DIR"
if [ "$UPDATE_MODE" = "1" ]; then
  bash "${ROOT_DIR}/scripts/options_upgrade_guard.sh" "$ROOT_DIR" "${ROOT_DIR}/algo_trader.sql"
fi
backup_database_for_update

BACKUP_DIR="$(mktemp -d "${ROOT_DIR}/.installer-backup.XXXXXX")"
[ -f "${ROOT_DIR}/.env" ] && cp "${ROOT_DIR}/.env" "${BACKUP_DIR}/root.env"
[ -f "${MIDDLE_DIR}/.env" ] && cp "${MIDDLE_DIR}/.env" "${BACKUP_DIR}/middle.env"
[ -f "$SCREENERS_ENV" ] && cp "$SCREENERS_ENV" "${BACKUP_DIR}/screeners_service.env"
chmod 700 "$BACKUP_DIR"
chmod 600 "${BACKUP_DIR}"/*.env 2>/dev/null || true
activate_prepared_plugins
mv "$ROOT_CANDIDATE" "${ROOT_DIR}/.env"
mv "$MIDDLE_CANDIDATE" "${MIDDLE_DIR}/.env"
mv "$SCREENERS_CANDIDATE" "$SCREENERS_ENV"
chmod 600 "${ROOT_DIR}/.env" "${MIDDLE_DIR}/.env" "$SCREENERS_ENV"

migrate_legacy_compose_owned_shared_network "$(read_env_value "${ROOT_DIR}/.env" ATI_NETWORK_NAME)"

if contains_profile "$ENABLED_ADAPTERS" ibkr_paper; then
  ensure_ib_gateway_settings_permissions
  docker compose --env-file "${MIDDLE_DIR}/.env" -f "${MIDDLE_DIR}/docker-compose.yml" --profile ib up -d
else
  docker compose --env-file "${MIDDLE_DIR}/.env" -f "${MIDDLE_DIR}/docker-compose.yml" up -d
fi
mark_shared_network_migrated

wait_for_mariadb() {
  local tries=60
  while [ "$tries" -gt 0 ]; do
    if docker compose -f "${MIDDLE_DIR}/docker-compose.yml" exec -T mariadb sh -c "[ -f /var/lib/mysql/.my-healthcheck.cnf ] && mariadb --defaults-extra-file=/var/lib/mysql/.my-healthcheck.cnf -h 127.0.0.1 -N -e 'SELECT 1' >/dev/null" >/dev/null 2>&1; then return 0; fi
    if printf '%s\n' "$MARIADB_PASSWORD" | docker compose -f "${MIDDLE_DIR}/docker-compose.yml" exec -T mariadb sh -c 'IFS= read -r MYSQL_PWD; export MYSQL_PWD; mariadb -uroot -h 127.0.0.1 -N -e "SELECT 1" >/dev/null' >/dev/null 2>&1; then return 0; fi
    sleep 2; tries=$((tries - 1))
  done
  return 1
}
wait_for_mariadb || { echo "MariaDB is not ready." >&2; exit 1; }

SQL_PASSWORD="$(printf '%s' "$MARIADB_PASSWORD" | sed -e 's/\\/\\\\/g' -e "s/'/\\\\'/g")"
INIT_SQL="CREATE DATABASE IF NOT EXISTS algo_trader; CREATE DATABASE IF NOT EXISTS algo_trader_backtest; CREATE USER IF NOT EXISTS 'algo_trader'@'%' IDENTIFIED BY '${SQL_PASSWORD}'; CREATE USER IF NOT EXISTS 'algo_trader_backtest'@'%' IDENTIFIED BY '${SQL_PASSWORD}'; GRANT ALL PRIVILEGES ON algo_trader.* TO 'algo_trader'@'%'; GRANT ALL PRIVILEGES ON algo_trader_backtest.* TO 'algo_trader_backtest'@'%'; FLUSH PRIVILEGES;"
{ printf '%s\n' "$MARIADB_PASSWORD"; printf '%s\n' "$INIT_SQL"; } | docker compose -f "${MIDDLE_DIR}/docker-compose.yml" exec -T mariadb sh -c 'IFS= read -r MYSQL_PWD; export MYSQL_PWD; exec mariadb -uroot -h 127.0.0.1' >/dev/null

docker compose --env-file "${MIDDLE_DIR}/.env" -f "${MIDDLE_DIR}/docker-compose.yml" exec -T \
  -e REDISCLI_AUTH="$REDIS_PASSWORD" redis redis-cli SET broker_runner:active_adapter_id \
  "$INITIAL_ADAPTER" >/dev/null
echo "Active adapter selection updated to: ${INITIAL_ADAPTER}"

if ! verify_report_archive_schema; then
  echo "Report archive schema requires the additive installer upgrade."
fi
{ printf '%s\n' "$MARIADB_PASSWORD"; cat "${ROOT_DIR}/algo_trader.sql"; } | docker compose -f "${MIDDLE_DIR}/docker-compose.yml" exec -T mariadb sh -c 'IFS= read -r MYSQL_PWD; export MYSQL_PWD; exec mariadb -uroot -h 127.0.0.1 algo_trader' >/dev/null
# CREATE IF NOT EXISTS cannot repair an incompatible existing table. Fail closed
# before recreating applications; never synthesize historical plans or scans.
verify_report_archive_schema || {
  echo "Report archive schema upgrade is incomplete; application update aborted." >&2
  exit 1
}

echo "Seeding installed Adapter Catalog and importing legacy Broker Profiles..."
docker compose -f "${ROOT_DIR}/docker-compose.yml" run --rm --no-deps \
  broker-runner-service python scripts/adapters/bootstrap_broker_profiles.py \
  --enabled-adapters "$ENABLED_ADAPTERS" --app-version "$backend_app_version"

if [ -z "$LOCAL_IMAGE_TAG" ]; then
  pull_application_images
fi
if [ "$UPDATE_MODE" = "1" ]; then
  (cd "$ROOT_DIR" && docker compose -f docker-compose.yml up -d --wait --wait-timeout 120 --force-recreate)
else
  (cd "$ROOT_DIR" && docker compose -f docker-compose.yml up -d --wait --wait-timeout 120)
fi

validate_active_adapter_contract() {
  local tries=60
  echo "Validating the active Adapter contract..."
  while [ "$tries" -gt 0 ]; do
    if (cd "$ROOT_DIR" && docker compose -f docker-compose.yml exec -T broker-runner-service python -c \
      'import json, urllib.request; manifest=json.load(urllib.request.urlopen("http://127.0.0.1:8115/broker/manifest", timeout=10)); capabilities=manifest.get("capabilities") or {}; adapter_id=str(manifest.get("adapter_id") or ""); assert adapter_id != "ibkr_paper" or capabilities.get("supports_screener") is True, "IBKR Adapter does not declare supports_screener"') >/dev/null 2>&1; then
      echo "Active Adapter contract validated."
      return 0
    fi
    sleep 2
    tries=$((tries - 1))
  done
  echo "Active Adapter contract validation failed." >&2
  (cd "$ROOT_DIR" && docker compose -f docker-compose.yml exec -T broker-runner-service python -c \
    'import json, urllib.request; manifest=json.load(urllib.request.urlopen("http://127.0.0.1:8115/broker/manifest", timeout=10)); capabilities=manifest.get("capabilities") or {}; adapter_id=str(manifest.get("adapter_id") or ""); assert adapter_id != "ibkr_paper" or capabilities.get("supports_screener") is True, "IBKR Adapter does not declare supports_screener"')
}
validate_active_adapter_contract

if [ -n "$PLUGIN_BACKUP_DIR" ] && [ -e "$PLUGIN_BACKUP_DIR" ]; then
  run_install_operation "remove previous Adapter plugin backup at ${PLUGIN_BACKUP_DIR}" rm -rf "$PLUGIN_BACKUP_DIR"
fi
rm -rf "$BACKUP_DIR"
ati_record_component "$ROOT_DIR" trading "$PREVIOUS_COMPONENTS"
# Complete independent offline tools even when an old Cloud connector needs review.
if ati_component_has "$COMPONENTS" research; then
  bash "$ROOT_DIR/scripts/install_local_tools.sh" install
  ati_record_component "$ROOT_DIR" research "$(ati_detect_components "$ROOT_DIR" "$ATI_ENVIRONMENT_DIR")"
fi
# Fresh local use completes without binding. Explicitly requested or previously
# configured connectors retain their strict signed-grant/identity update protocol.
ati_install_studio_connectors "$ROOT_DIR" "$COMPONENTS" "$STUDIO_CONNECT"
install_selected_agent

if ! wait_for_http "$APP_URL" 90; then
  echo "Trading containers started, but the local console did not respond at $APP_URL." >&2
  exit 1
fi
open_browser
echo "Done. Open ${APP_URL} and log in with:"
echo "  username: ${CURRENT_ADMIN_USERNAME}"
echo "  password: see ADMIN_PASSWORD in ${ROOT_DIR}/.env"
echo "Generated service passwords are stored in:"
echo "  ${ROOT_DIR}/.env"
echo "  ${MIDDLE_DIR}/.env"
echo "Keep these permission-controlled files private and do not commit them to Git."
