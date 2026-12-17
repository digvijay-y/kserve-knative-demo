#!/usr/bin/env bash
set -u

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/versions.env"
errors=0

check_command() {
  if command -v "$1" >/dev/null 2>&1; then
    printf 'OK      %s: %s\n' "$1" "$(command -v "$1")"
  else
    printf 'MISSING %s: install it and place it on PATH\n' "$1"
    errors=$((errors + 1))
  fi
}

for tool in docker kind kubectl helm yq git python3; do check_command "$tool"; done
printf '\nHost: %s; CPUs: %s\n' "$(uname -m)" "$(getconf _NPROCESSORS_ONLN 2>/dev/null || printf unknown)"
if command -v free >/dev/null 2>&1; then free -h | awk 'NR==1 || NR==2 {print}'; fi

if command -v docker >/dev/null 2>&1; then
  if docker info --format 'Docker server {{.ServerVersion}} ({{.OSType}}/{{.Architecture}})' 2>/dev/null; then
    :
  else
    printf 'BLOCKED Docker daemon is unavailable; kind cannot create the planned cluster. Check that Docker is running and this user can access its socket.\n'
    errors=$((errors + 1))
  fi
fi

printf '\nPlanned cluster: %s; context: %s; namespace: %s\n' "$CLUSTER_NAME" "$EXPECTED_CONTEXT" "$NAMESPACE"
for name in KUBERNETES_VERSION KIND_NODE_IMAGE KSERVE_STORAGE_INITIALIZER_IMAGE KSERVE_SKLEARN_RUNTIME_IMAGE MINIO_SERVER_IMAGE SCIKIT_LEARN_VERSION JOBLIB_VERSION; do
  value="${!name}"
  if [[ "$value" == UNVERIFIED ]]; then
    printf 'UNSET   %s: choose and verify before bootstrap\n' "$name"
    errors=$((errors + 1))
  else
    printf 'SET     %s=%s\n' "$name" "$value"
  fi
done

if (( errors > 0 )); then
  printf '\nPreflight found %d item(s) to resolve.\n' "$errors"
  exit 1
fi
printf '\nPreflight passed. This checks prerequisites only; it does not validate a running KServe stack.\n'
