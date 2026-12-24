#!/usr/bin/env bash
# Scenario 02 solution.
# Diagnosis path you would walk in the exam:
#   kubectl logs deploy/inventory-api -n secure-app
#       -> "configmap list returned HTTP 403"
#          403 = authenticated but NOT authorized, so this is RBAC,
#          not a network or token problem (that would be 401 / timeout).
#   kubectl get pod -n secure-app -o yaml | grep serviceAccountName
#       -> inventory-sa: that is the identity being refused.
#   kubectl auth can-i list configmaps -n secure-app \
#     --as=system:serviceaccount:secure-app:inventory-sa
#       -> "no": confirms the missing grant before touching anything.
#   kubectl get role,rolebinding -n secure-app
#       -> empty: nothing grants the SA anything; create Role + RoleBinding.
# Trap: grant ONLY get+list on configmaps; the verifier rejects extra
# verbs (watch, *) because least-privilege is the lesson.
set -euo pipefail

# both objects are imperative one-liners; no YAML needed
kubectl create role configmap-reader -n secure-app \
  --verb=get --verb=list --resource=configmaps

kubectl create rolebinding inventory-sa-binding -n secure-app \
  --role=configmap-reader \
  --serviceaccount=secure-app:inventory-sa

# RBAC is evaluated per request: no restart needed, the next poll
# (at most 10s away) already returns 200. Wait for it to land.
kubectl auth can-i list configmaps -n secure-app \
  --as=system:serviceaccount:secure-app:inventory-sa

echo "waiting for the app's next poll to log HTTP 200..."
for i in $(seq 1 12); do
  if kubectl logs deployment/inventory-api -n secure-app --tail=1 2>/dev/null \
      | grep -q "configmap list returned HTTP 200"; then
    break
  fi
  sleep 3
done
kubectl logs deployment/inventory-api -n secure-app --tail=3

echo "done; run: bash lab.sh verify"
