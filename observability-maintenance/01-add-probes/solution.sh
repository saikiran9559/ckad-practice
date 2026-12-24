#!/usr/bin/env bash
# Scenario 01 solution.
# In the exam you would:
#   kubectl edit deployment api -n observe
# and paste the two probe blocks under spec.template.spec.containers[0],
# adapted from the kubernetes.io page found by searching
# "Configure Liveness, Readiness and Startup Probes".
# Scripted here as a strategic merge patch (same end state as edit).
# Trap: the probes belong on the POD TEMPLATE inside the deployment,
# not on the running pods; editing a pod directly is rejected and
# would be thrown away by the next rollout anyway.
set -euo pipefail

kubectl patch deployment api -n observe --type strategic --patch '
spec:
  template:
    spec:
      containers:
      - name: api                 # strategic merge keys on the container name
        readinessProbe:
          httpGet:
            path: /
            port: 80
          initialDelaySeconds: 5
          periodSeconds: 10
        livenessProbe:
          tcpSocket:
            port: 80
          initialDelaySeconds: 15
          periodSeconds: 20
'

# the patch changes the pod template, so a new rollout starts; readiness
# gates it, which is exactly what the probes are for
kubectl rollout status deployment/api -n observe --timeout=120s

kubectl get deployment,pod -n observe
echo "done; run: bash lab.sh verify"
