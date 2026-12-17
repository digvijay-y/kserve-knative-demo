#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$root/versions.env"
mkdir -p "$root/.local"
export KUBECONFIG="$root/.local/kubeconfig"

if ! kind get clusters | grep -Fxq "$CLUSTER_NAME"; then
  kind create cluster --name "$CLUSTER_NAME" --image "$KIND_NODE_IMAGE" --wait 120s --kubeconfig "$KUBECONFIG"
else
  kind export kubeconfig --name "$CLUSTER_NAME" --kubeconfig "$KUBECONFIG"
fi

if [[ "$(kubectl config current-context)" != "$EXPECTED_CONTEXT" ]]; then
  echo "Refusing to install: expected context $EXPECTED_CONTEXT" >&2
  exit 1
fi
kubectl get node "${CLUSTER_NAME}-control-plane" >/dev/null

installer="$root/.local/kserve-v0.17.0-install.sh"
if [[ ! -f "$installer" ]]; then
  curl -fL --retry 3 --max-time 120 \
    "https://raw.githubusercontent.com/kserve/kserve/v0.17.0/hack/setup/quick-install/kserve-knative-mode-full-install-with-manifests.sh" \
    -o "$installer"
fi
printf '%s  %s\n' \
  '987ca2187885e4933f76abfc1207a043380630a1c1051e4676444432b24ccc17' \
  "$installer" | sha256sum -c -

export DEPLOYMENT_MODE=Knative
export NETWORK_LAYER=istio
export ENABLE_KSERVE=true
export ENABLE_LLMISVC=false
export ENABLE_LOCALMODEL=false

patched="$root/.local/kserve-v0.17.0-install-patched.sh"
sed 's|https://istio-release.storage.googleapis.com/charts|https://blob.istio.io/istio-release/charts|g' \
  "$installer" > "$patched"
bash "$patched"

kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
kubectl wait --for=condition=Available -n kserve deployment/kserve-controller-manager --timeout=300s
kubectl get clusterservingruntime kserve-sklearnserver
kubectl get knativeserving -n knative-serving
