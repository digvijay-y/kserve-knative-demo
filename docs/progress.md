# Implementation progress

## Task 1 — Inspect prerequisites and lock compatible versions

**Status: release and local image pins complete; cluster compatibility still awaits Task 2.**

Host observations (2026-12-16): Linux x86_64, 16 CPUs, approximately 30 GiB RAM. `kind v0.31.0`, `kubectl v1.35.2`, Python 3.12.3, Docker CLI, and Helm are installed. The Docker daemon check failed with permission denied on `/var/run/docker.sock`; therefore no cluster can be created or node image pulled from this session. Helm is installed from Snap but currently fails because snap-confine refuses to run in the current environment. `yq` is not installed. The preflight script reports these issues and unresolved image/runtime pins.

The Docker CLI version and server versions could not be queried. The host has enough reported CPU and memory for a local trial in principle, but available resources do not prove the selected stack fits.

Initial version baseline chosen for investigation: KServe 0.17.0, cert-manager 1.17.0, Istio 1.27.1, Knative Operator 1.21.1, Knative Serving 1.21.1, based on the [official KServe 0.17 dependency matrix](https://kserve.github.io/website/docs/0.17/install/dependencies). The release's quickstart and canary docs are [here](https://kserve.github.io/website/docs/0.17/getting-started/quickstart-guide) and [here](https://kserve.github.io/website/docs/0.17/model-serving/predictive-inference/rollout-strategies/canary-example). These versions are candidates only; no compatibility stack has been installed or verified.

The MinIO server is built locally from a pinned source tag. The artifact uploader will use a pinned Python S3 client, so no MinIO client image is needed. Task 2 must load the local image into kind and prove it runs there.

Update 2026-12-17: Docker access worked with elevated execution. Pulled `kindest/node:v1.32.0` and verified digest `sha256:c48c62eac5da28cdadcf560d1d8616cfa6783b58f0d94cf63ad1bf49600cb027`. The [KServe 0.17 released cluster resources](https://github.com/kserve/kserve/releases/download/v0.17.0/kserve-cluster-resources.yaml) specify `kserve/sklearnserver:v0.17.0`; the [released KServe manifest](https://github.com/kserve/kserve/releases/download/v0.17.0/kserve.yaml) specifies `kserve/storage-initializer:v0.17.0`. The [sklearn server pyproject](https://github.com/kserve/kserve/blob/v0.17.0/python/sklearnserver/pyproject.toml) constrains scikit-learn to `~=1.5.1` and joblib to `>=1.4.0,<2.0.0`; the local training pins are 1.5.1 and 1.4.2. `docker manifest inspect` found both KServe images. MinIO tags tried on Quay returned `no such manifest`; Docker Hub tags returned access denied. MinIO images remain unresolved.

Update 2026-12-17: The user built `kserve-demo/minio:RELEASE.2025-09-07T16-13-09Z` from the [official MinIO source tag](https://github.com/minio/minio/tree/RELEASE.2025-09-07T16-13-09Z). Verified local source commit `07c3a429bfed433e49018cb0f78a52145d4bedeb`, image ID `sha256:8ce7ae0e9f44eae39674e5daff058c427c54845e7438c42b9c3033502789b69a`, architecture amd64, and successful `minio --version` execution. The binary prints `DEVELOPMENT.GOGET` because the simple build omitted release metadata. Provenance is the source commit and local image ID, not that banner. Elevated host checks found Docker 29.10.2, Helm 4.3.3, and yq 0.0.0. Helm 4 compatibility with the KServe install procedure remains to be checked during Task 2.

Elevated `./scripts/preflight.sh` passed on 2026-12-17. Task 1 was marked complete.

## Task 2 — Bootstrap the isolated cluster

**Status: in progress.** `kind create cluster --name kserve-demo --image kindest/node:v1.32.0 --wait 120s` completed and selected context `kind-kserve-demo`. `kind load docker-image kserve-demo/minio:RELEASE.2025-09-07T16-13-09Z --name kserve-demo` completed. Controllers, runtime, and namespace have not yet been installed. Bootstrap script and context guards remain to be implemented; do not mark Task 2 complete.

Files created: `.gitignore`, `versions.env`, `scripts/preflight.sh`. The preflight script is read-only and exits nonzero when prerequisites are missing or versions remain unresolved.
