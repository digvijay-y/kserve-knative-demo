# Implementation plan: KServe and Knative demo

## Goal and boundaries

Build a reproducible local demonstration for a 25-minute conference talk. The live demonstration has a six-minute target. Explain artifact access, startup dependencies, revisions, traffic routing, and troubleshooting.

Use Kubernetes, KServe in Knative mode, Knative Serving, Istio, MinIO, and a small CPU scikit-learn Iris classifier. Use public data and original code. Keep installation outside the live presentation. The local credential demonstration uses a Kubernetes Secret and ServiceAccount; it does not demonstrate cloud workload identity. Explain cloud identity separately using a diagram.

Do not claim production readiness, production GPU support, scale-to-zero validation, multi-cloud validation, or an implemented Alibaba OSS integration. Relate the failure to the speaker's actual OSS experience only after obtaining their specific, publishable details. Never invent those details.

## Instructions for the implementing model

1. Read this file and the README before changing files. Inspect applicable AGENTS.md instructions.
2. Work on the first incomplete task below. Finish its acceptance checks before proceeding.
3. Inspect existing files first; preserve user edits and already completed work.
4. Record the exact commands and useful results in `docs/progress.md`. Record failures honestly. Mark a task complete only after its checks pass.
5. If blocked, record the blocker and the next concrete action. Do not substitute fabricated output or mark an untested feature complete. Continue only tasks independent of that blocker.
6. Use a dedicated local cluster and namespace. Never modify an unrelated current Kubernetes context. Scripts must check the expected context before writes.
7. Do not commit secrets, cloud credentials, kubeconfigs, or proprietary code. Generate local demo credentials into ignored files and avoid printing them.
8. Do not publish a repository or deploy to a cloud account without user authorization. Local project implementation and an isolated local demo are the intended scope.
9. No agent delegation is required. Follow the tasks sequentially.

## Planned repository layout

```text
README.md
PLAN.md
.gitignore
Makefile
versions.env
requirements-model.txt
models/train.py
models/probe.json
models/metadata.json
manifests/minio/
manifests/serving/credentials.example.yaml
manifests/serving/v1.yaml
manifests/serving/v2-canary.yaml
manifests/serving/broken.yaml
scripts/preflight.sh
scripts/bootstrap.sh
scripts/prepare.sh
scripts/request.py
scripts/traffic.py
scripts/reset.sh
scripts/cleanup.sh
docs/architecture.md
docs/demo-script.md
docs/troubleshooting.md
docs/progress.md
docs/validation.md
artifacts/                 # Generated model files; ignored
.local/                    # Generated credentials and local state; ignored
```

Files above are targets to create during implementation, not existing deliverables. Prefer a small set of readable scripts over a general-purpose platform.

## Task 1 — Inspect prerequisites and lock compatible versions

- [x] Complete

Inspect the host's container runtime, CPU architecture, available resources, and installed tools. Select kind as the default local cluster. Record any reason to use another local cluster instead.

Consult official documentation for the selected KServe release and its compatible Kubernetes, Knative, Istio, and cert-manager versions. The linked canary example below is explicitly for KServe 0.17; do not assume its installation instructions or deployment-mode annotation apply unchanged to another release.

Create `versions.env` containing exact versions for cluster tools, node image, controllers, serving runtime, storage initializer, MinIO server, and Python model dependencies. Use a pinned Python S3 client for artifact upload, so a MinIO client image is unnecessary. Avoid `latest`. Verify selected images can actually be retrieved or built for the host architecture. Ensure the training scikit-learn version matches the serving runtime's model-loading requirements.

Create `.gitignore` for credentials, virtual environments, generated artifacts, and local cluster state. Implement a read-only preflight script that reports missing prerequisites and checks resources against the selected stack's requirements. Record the chosen cluster name `kserve-demo`, expected context `kind-kserve-demo`, and namespace `kserve-demo`.

Acceptance: version sources are linked in `docs/progress.md`; preflight gives actionable results; no claim of a compatible working stack until Task 2 passes.

## Task 2 — Bootstrap the isolated cluster

- [ ] Complete

Implement `scripts/bootstrap.sh` with explicit context selection and readiness timeouts. Create the dedicated cluster, then install prerequisites in their documented order, including cert-manager if required, Istio plus Knative's Istio networking integration, Knative Serving, KServe, and the sklearn serving runtime. Enable init-container support if the selected Knative configuration requires it.

Configure KServe's Knative deployment mode using the chosen release's documented value. Do not depend on an implicit default. Choose one reproducible ingress method: local gateway port-forward plus the correct Host header is acceptable. Document how its process is started and stopped.

Acceptance: required controllers and serving runtime are present and healthy; bootstrap can be rerun without damaging existing demo resources; scripts refuse a mismatched context. Save concise readiness evidence.

## Task 3 — Produce two distinguishable model artifacts

- [ ] Complete

Use sklearn's bundled Iris dataset and a fixed random seed. Train two small classifiers with documented parameter differences. Find a deterministic probe input for which their class predictions differ. Save that input in `models/probe.json` and the expected class-to-version mapping in `models/metadata.json`.

If two normal training configurations do not yield a useful disagreement, search a bounded, documented set of parameters and probe inputs. Fail clearly when no disagreement is found. Do not silently alter response labels or describe a synthetic demonstration artifact as a model-quality improvement.

Write both artifacts into separate immutable prefixes, `artifacts/iris/v1/` and `artifacts/iris/v2/`, using the filenames and serialization expected by the selected sklearn runtime. Record hashes and training dependency versions. Choose the supported inference protocol and use it consistently in the request scripts.

Acceptance: fresh-process loading of both saved models succeeds; the same saved probe produces two different, documented predictions; rerunning generation reproduces the predictions.

## Task 4 — Prepare MinIO and storage access

- [ ] Complete

Deploy pinned MinIO with storage sufficient to survive demo pod restarts. Generate local credentials and create bucket `models`. Upload artifacts to `iris/v1/` and `iris/v2/` with a pinned Python S3 client. Use a scoped read-only inference credential if supported by the selected MinIO setup; retain upload/admin credentials only in preparation tooling.

Create a dedicated inference ServiceAccount and credential Secret using the selected KServe release's documented S3 settings: endpoint, TLS behavior, region, and credential association. Reference the ServiceAccount from the predictor. Keep actual Secret manifests under `.local/`; checked-in examples must contain placeholders. Explain that any HTTP endpoint is confined to this local demo.

Acceptance: both object prefixes are readable with the inference identity; invalid credentials fail; no anonymous bucket access is needed. Ensure the public README contains no generated credentials.

## Task 5 — Serve V1 through the gateway

- [ ] Complete

Create `v1.yaml` for InferenceService `iris-demo`, pointing to `s3://models/iris/v1/`. Set modest CPU/memory requests based on the runtime and a minimum of one replica for predictable presentation behavior.

Apply credentials and V1. Wait with a bounded timeout. Inspect the initializer logs, pod events, InferenceService conditions, and Knative resources. Implement `scripts/request.py` to reach the chosen gateway with the correct Host header, send the saved probe, check HTTP status, and validate the prediction against metadata.

Acceptance: initializer downloads the artifact successfully; the predictor becomes ready; a request through ingress returns the expected V1 result. Record actual startup duration and the exact working request command.

## Task 6 — Demonstrate and count 90/10 traffic

- [ ] Complete

Create `v2-canary.yaml` with the same InferenceService name and ServiceAccount as V1, V2's storage URI, and the documented Knative canary configuration. In the referenced 0.17 example, `canaryTrafficPercent: 10` belongs under `spec.predictor`, alongside `model`; verify this against the installed release's CRD.

Wait for the new revision to become ready. Read the effective traffic targets and show that V1 remains the stable revision while V2 receives 10%. Manage rollout through KServe; avoid manually patching the generated Knative Service, which KServe may reconcile.

Implement `scripts/traffic.py` to send roughly 100 requests using the saved probe. Print observed V1 and V2 counts, percentages, errors, and unknown responses. Infer the version only from the verified distinct predictions for this probe. Label that method clearly; it is not a general model-version identifier.

Acceptance: two revisions are ready; configured targets show 90/10; repeated requests observe both predictions. Do not require exactly 90 and 10 responses, and never change counters to match the target. If sampling is inconclusive, increase the sample count and check routing. Document a release-supported way to inspect each revision directly if needed.

## Task 7 — Build and diagnose a storage failure

- [ ] Complete

Create a separate InferenceService `iris-broken`, a separate ServiceAccount, and a separate Secret containing intentionally invalid MinIO credentials. Use a valid artifact URI so authentication is the only deliberate fault. Keep the successful service's credentials intact.

Prepare commands with the demo namespace and context to:

```bash
kubectl get isvc
kubectl get pods
kubectl describe pod <broken-pod>
kubectl logs <broken-pod> -c storage-initializer
```

Use label selection to find the broken service's pod. Add `--previous` only when the desired logs belong to a prior container attempt. Capture the real error wording rather than promising a particular HTTP status. Explain that a regular init container must finish successfully before the predictor starts.

Repair the broken service by switching it to the known-good demo ServiceAccount and waiting for the resulting rollout. Include the repair in documentation even if presentation time permits only diagnosis. Verify the repaired endpoint returns the expected result.

Acceptance: failure originates in storage authentication; the initializer logs expose it; the predictor is blocked; `iris-demo` continues responding; the repair restores `iris-broken`.

## Task 8 — Make preparation, reset, and cleanup repeatable

- [ ] Complete

Add Makefile targets for `preflight`, `bootstrap`, `prepare`, `deploy-v1`, `canary`, `traffic`, `broken`, `repair`, `reset`, and `cleanup`. Document each target's effects.

Preparation must upload models and pull images onto the actual cluster nodes, not merely into the host image cache. Pre-create the broken service shortly before presentation if needed to avoid spending stage time on backoff. Keep a record of ingress prerequisites.

Reset must restore the baseline V1 rollout reproducibly. Simply reapplying V1 after a canary may retain rollout history; if necessary, delete and recreate only demo InferenceServices and wait for their owned resources to disappear. Never delete the namespace or cluster during an ordinary reset.

Cleanup must explicitly target only the dedicated demo resources or named cluster. Document that deleting the cluster destroys local demo state. Never use an unqualified delete against the current context.

Acceptance: perform prepare → V1 → canary → failure → repair → reset twice. Both runs produce the same visible behavior. Record timings and any remaining manual actions.

## Task 9 — Write architecture and speaker materials

- [ ] Complete

Create `docs/architecture.md` with a Mermaid diagram distinguishing control-plane reconciliation, artifact download during startup, and inference request routing. Show storage initializers inside revision pods, downloading from MinIO into a shared model volume; model servers load that volume. MinIO is not on the per-request inference path. Show Knative's routing configuration being implemented through Istio rather than implying an extra generic router process.

Create `docs/troubleshooting.md` mapping observable symptoms to commands and likely causes: initializer authentication failure, object not found, runtime model-load failure, revision not ready, and ingress Host mismatch. Include only the storage-authentication failure in the required live demo.

Create `docs/demo-script.md` with copyable commands, expected observations, speaking notes, and the following time targets:

| Time | Action | Explanation |
| --- | --- | --- |
| 45 seconds | Architecture and uploaded artifacts | Artifact storage |
| 45 seconds | Apply credentials and V1 | Authentication |
| 60 seconds | Initializer logs and readiness | Startup lifecycle |
| 30 seconds | Send the fixed probe | Inference endpoint |
| 90 seconds | Apply V2 and show request counts | Progressive delivery |
| 60 seconds | Inspect the prepared broken service | Troubleshooting |
| 30 seconds | Connect to verified OSS experience | Platform integration |

Keep the talk's cloud workload identity explanation separate from the demonstrated Secret-based authentication. Add a placeholder asking the speaker to supply the actual Alibaba OSS compatibility issue, its diagnosis, and their solution. Do not fill that placeholder with guesses.

Acceptance: the script references real files and tested commands; timings are explicitly targets; statements distinguish demonstrated behavior from experience or future work.

## Task 10 — Rehearse and record the validation status

- [ ] Complete

Run the documented setup on a fresh dedicated cluster and follow the live script. Record software versions, host resources, artifact hashes, results, observed timings, and any limitations in `docs/validation.md`. Record a backup video or terminal capture that contains no credentials. If capture tooling is unavailable, record that as outstanding rather than claiming a backup exists.

Update README with prerequisites, quick start, presentation commands, cleanup, architecture link, troubleshooting link, and accurate validation status. Keep setup and demo instructions separate. Provide a fallback in the speaker script for a revision taking longer than the stage budget, using the recorded run when available.

Acceptance: another person can follow README without guessing configuration; both revisions serve distinguishable responses; configured 90/10 routing is observable; storage failure and repair are verified; all unresolved limitations are explicit.

## Reference starting points

- KServe 0.17 canary example: https://kserve.github.io/website/docs/0.17/model-serving/predictive-inference/rollout-strategies/canary-example
- KServe Knative installation and compatibility matrix: https://kserve.github.io/website/docs/admin-guide/serverless
- KServe storage overview: https://kserve.github.io/website/docs/next/model-serving/storage/overview
- KServe S3 credentials and endpoint configuration: https://kserve.github.io/website/docs/next/model-serving/storage/providers/s3
- Knative traffic management: https://knative.dev/docs/serving/samples/traffic-splitting/

The `next` and unversioned links are discovery starting points. Replace them in implementation documentation with documentation matching the pinned releases. Do not mix release-specific examples without verification.
