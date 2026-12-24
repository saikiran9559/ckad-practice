#!/usr/bin/env bash
# Scenario 03 solution.
# The exam flow you would walk:
#   helm repo add podinfo https://stefanprodan.github.io/podinfo
#   helm repo update                        # repos are cached locally; add is not enough
#   helm search repo podinfo                # proves the chart is visible, shows versions
#   helm install ... --set replicaCount=2   # revision 1
#   helm upgrade ... --set both values      # revision 2; TRAP: upgrade starts from
#                                           # chart DEFAULTS, values not repeated are lost
#   helm list -n deploy                     # revision column shows 2, status deployed
#   helm get values frontend -n deploy      # what the release REALLY has
set -euo pipefail

# step 1: repo add + update (update matters: search/install read the local cache)
helm repo add podinfo https://stefanprodan.github.io/podinfo
helm repo update

# step 2: install at revision 1 with 2 replicas
helm install frontend podinfo/podinfo -n deploy --set replicaCount=2
kubectl rollout status deployment/frontend-podinfo -n deploy --timeout=180s

# step 3: upgrade to revision 2. replicaCount is passed AGAIN: helm
# upgrade does not remember previous --set values unless you repeat
# them or pass --reuse-values.
helm upgrade frontend podinfo/podinfo -n deploy \
  --set replicaCount=2 \
  --set ui.message="v2 rollout"
kubectl rollout status deployment/frontend-podinfo -n deploy --timeout=180s

# step 4: confirm revision 2 and the effective values
helm list -n deploy
helm get values frontend -n deploy

echo "done; run: bash lab.sh verify"
