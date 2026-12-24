#!/usr/bin/env bash
# Scenario 03 solution.
# Diagnosis path you would walk in the exam:
#   kubectl get deployment api -n quota-ns          # 0/2, but no error
#   kubectl describe deployment api -n quota-ns     # events empty: deployments
#                                                   # do not create pods
#   kubectl describe rs -n quota-ns                 # FailedCreate: "forbidden:
#                                                   # failed quota: compute-quota:
#                                                   # must specify limits.cpu,..."
#   kubectl get resourcequota compute-quota -n quota-ns  # the quota forcing it
# Mechanism: when a ResourceQuota in a namespace tracks cpu/memory, the
# quota admission REJECTS any pod that does not declare those values.
# The deployment stays green (its own spec is valid); only pod creation
# fails, which is why the error hides on the replicaset.
set -euo pipefail

# part (a): capture the event line that names the quota failure
kubectl get events -n quota-ns --field-selector reason=FailedCreate \
  -o jsonpath='{.items[0].message}' | grep "failed quota" > /root/quota-error.txt
cat /root/quota-error.txt

# part (b): patch the pod template in place; same object, new template
# (kubectl set resources = exam-speed, no YAML editing)
kubectl set resources deployment api -n quota-ns \
  --requests=cpu=200m,memory=128Mi \
  --limits=cpu=500m,memory=256Mi

# part (c): the replicaset retries pod creation by itself once the
# template satisfies the quota; just wait for the rollout
kubectl rollout status deployment/api -n quota-ns --timeout=120s

kubectl get deployment api -n quota-ns
kubectl describe resourcequota compute-quota -n quota-ns
echo "done; run: bash lab.sh verify"
