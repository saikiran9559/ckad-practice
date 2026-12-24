#!/usr/bin/env bash
# Scenario 02 solution.
# Diagnosis path you would walk in the exam:
#   kubectl get pod web-app -n design               # Init:0/1, Pending, 0 restarts
#   kubectl describe pod web-app -n design          # Events: FailedMount,
#                                                   # 'configmap "app-config" not found'
#   kubectl get configmap -n design                 # only app-cfg exists: the
#                                                   # teammate typo'd the NAME
# The fix is to create the object the pod spec actually references. The
# constraints forbid touching the pod or app-cfg, which blocks the two
# shortcuts (recreating the pod against app-cfg, or renaming app-cfg).
# The kubelet retries volume mounts with backoff, so once app-config
# exists the init container runs and the pod starts BY ITSELF.
set -euo pipefail

# same data the teammate intended, under the name the pod expects
kubectl create configmap app-config -n design \
  --from-literal=app.properties=mode=production

echo "waiting for the kubelet to retry the mount (backoff can take ~2 min)..."
kubectl wait --for=condition=Ready pod/web-app -n design --timeout=180s

kubectl get pod web-app -n design
echo "done; run: bash lab.sh verify"
