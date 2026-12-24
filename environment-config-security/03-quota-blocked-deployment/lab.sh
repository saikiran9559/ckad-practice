#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# environment-config-security/03-quota-blocked-deployment - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset)

do_setup() {
# Scenario 03 setup: namespace quota covers cpu/memory, deployment has
# no resources block, so the replicaset's pod creates are REJECTED by
# the quota admission (the planted fault).
set -euo pipefail

echo "🔧 Setting up scenario 03: quota-blocked deployment..."

kubectl create namespace quota-ns --dry-run=client -o yaml | kubectl apply -f -

# clean reruns: drop previous attempt's objects and answer file
kubectl delete deployment api -n quota-ns --ignore-not-found 2>/dev/null || true
kubectl delete resourcequota compute-quota -n quota-ns --ignore-not-found 2>/dev/null || true
rm -f /root/quota-error.txt /tmp/.ckad-ecs03-deploy-uid

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: ResourceQuota
metadata:
  name: compute-quota
  namespace: quota-ns
spec:
  hard:
    requests.cpu: "1"
    requests.memory: 1Gi
    limits.cpu: "2"
    limits.memory: 2Gi
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: quota-ns
  labels:
    app: api
spec:
  replicas: 2
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
      - name: api
        image: busybox:1.36
        command: ["sh", "-c", "sleep 3600"]
        # FAULT: no resources block, so the quota rejects every pod
EOF

# marker: verify compares this UID so a delete+recreate of the deployment fails
kubectl get deployment api -n quota-ns -o jsonpath='{.metadata.uid}' > /tmp/.ckad-ecs03-deploy-uid

# prove the fault landed: 0 available replicas AND a FailedCreate event
# that names the quota must both show before we call it ready
FOUND=""
for i in $(seq 1 12); do
  AVAIL=$(kubectl get deployment api -n quota-ns -o jsonpath='{.status.availableReplicas}' 2>/dev/null)
  if [ -z "${AVAIL:-}" ] || [ "$AVAIL" = "0" ]; then
    if kubectl get events -n quota-ns --field-selector reason=FailedCreate \
         -o jsonpath='{.items[*].message}' 2>/dev/null | grep -q "failed quota"; then
      FOUND=yes
      break
    fi
  fi
  sleep 5
done
if [ -z "$FOUND" ]; then
  echo "❌ ERROR: no 'failed quota' FailedCreate event appeared; the fault did not land."
  echo "   Check 'kubectl describe rs -n quota-ns' and rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get deployment,resourcequota -n quota-ns
echo ""
echo "✅ Environment ready (FailedCreate confirmed). Start your timer!"
}

do_verify() {
# Scenario 03 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 03 ==="

# part (a): the error line was hunted down and saved
if [ -f /root/quota-error.txt ] && grep -q "failed quota" /root/quota-error.txt; then
  ok "/root/quota-error.txt holds the 'failed quota' error line"
else
  bad "/root/quota-error.txt missing or does not contain 'failed quota'"
fi

# part (b): resource values graded exactly
check "requests cpu=200m"    "$(jp deployment api -n quota-ns -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu}')" "200m"
check "requests memory=128Mi" "$(jp deployment api -n quota-ns -o jsonpath='{.spec.template.spec.containers[0].resources.requests.memory}')" "128Mi"
check "limits cpu=500m"      "$(jp deployment api -n quota-ns -o jsonpath='{.spec.template.spec.containers[0].resources.limits.cpu}')" "500m"
check "limits memory=256Mi"   "$(jp deployment api -n quota-ns -o jsonpath='{.spec.template.spec.containers[0].resources.limits.memory}')" "256Mi"

# part (c): both replicas up
check "deployment api has 2 ready replicas" "$(jp deployment api -n quota-ns -o jsonpath='{.status.readyReplicas}')" "2"

# constraint: quota untouched
check "compute-quota untouched (hard requests.cpu still 1)" \
  "$(jp resourcequota compute-quota -n quota-ns -o jsonpath='{.spec.hard.requests\.cpu}')" "1"

# the quota controller must account 2 x 200m = 400m; give it a moment
USED=""
for i in $(seq 1 6); do
  USED=$(jp resourcequota compute-quota -n quota-ns -o jsonpath='{.status.used.requests\.cpu}')
  [ "$USED" = "400m" ] && break
  sleep 5
done
check "quota used requests.cpu is 400m" "$USED" "400m"

# constraint: same deployment object, not a delete+recreate
WANT_UID=$(cat /tmp/.ckad-ecs03-deploy-uid 2>/dev/null)
check "deployment api is the original object (UID unchanged)" \
  "$(jp deployment api -n quota-ns -o jsonpath='{.metadata.uid}')" "${WANT_UID:-<marker missing, rerun setup>}"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 03 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 03..."

kubectl delete deployment api -n quota-ns --ignore-not-found 2>/dev/null || true
kubectl delete resourcequota compute-quota -n quota-ns --ignore-not-found 2>/dev/null || true
kubectl delete namespace quota-ns --ignore-not-found 2>/dev/null || true
rm -f /root/quota-error.txt /tmp/.ckad-ecs03-deploy-uid

echo "✅ Scenario 03 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
