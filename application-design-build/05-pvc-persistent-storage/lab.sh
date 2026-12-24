#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# application-design-build/05-pvc-persistent-storage - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (removes only this scenario's objects)

do_setup() {
# Scenario 05 setup: clean namespace plus a confirmed default
# StorageClass; the task depends on dynamic provisioning working.
set -euo pipefail

echo "🔧 Setting up scenario 05: PVC-backed persistent storage..."

kubectl create namespace design --dry-run=client -o yaml | kubectl apply -f -

# clean reruns: pod first, then the claim (pvc-protection ordering)
kubectl delete pod data-writer -n design --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pvc data-claim -n design --ignore-not-found 2>/dev/null || true

# the task says "use the default class"; fail loudly if there is none
DEFAULT_SC=$(kubectl get sc -o jsonpath='{.items[?(@.metadata.annotations.storageclass\.kubernetes\.io/is-default-class=="true")].metadata.name}' 2>/dev/null)
if [ -z "$DEFAULT_SC" ]; then
  echo "❌ ERROR: no default StorageClass on this cluster. On KillerCoda"
  echo "   kubeadm playgrounds local-path is the default; check 'kubectl get sc'."
  exit 1
fi

# prove the slate is clean before declaring ready
if kubectl get pvc data-claim -n design >/dev/null 2>&1; then
  echo "❌ ERROR: pvc data-claim still exists in design; rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state (default class: $DEFAULT_SC):"
kubectl get sc
kubectl get pvc,pod -n design 2>/dev/null || true
echo ""
echo "✅ Environment ready (default StorageClass confirmed). Start your timer!"
}

do_verify() {
# Scenario 05 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 05 ==="

check "PVC data-claim is Bound"       "$(jp pvc data-claim -n design -o jsonpath='{.status.phase}')" "Bound"
check "PVC requests 100Mi"            "$(jp pvc data-claim -n design -o jsonpath='{.spec.resources.requests.storage}')" "100Mi"
check "PVC accessMode is RWO"         "$(jp pvc data-claim -n design -o jsonpath='{.spec.accessModes[0]}')" "ReadWriteOnce"

check "pod data-writer is Running"    "$(jp pod data-writer -n design -o jsonpath='{.status.phase}')" "Running"
check "pod mounts claim data-claim"   "$(jp pod data-writer -n design -o jsonpath='{.spec.volumes[?(@.persistentVolumeClaim.claimName=="data-claim")].persistentVolumeClaim.claimName}')" "data-claim"
MOUNT=$(jp pod data-writer -n design -o jsonpath='{.spec.containers[0].volumeMounts[?(@.mountPath=="/data")].mountPath}')
check "claim mounted at /data"        "$MOUNT" "/data"

# the LESSON: data survived a pod delete+recreate. One line means the
# pod was never recreated; emptyDir would also reset to one line.
LINES=$(kubectl exec data-writer -n design -- sh -c 'grep -c started /data/log.txt' 2>/dev/null | tr -d '\r')
if [ "${LINES:-0}" -ge 2 ] 2>/dev/null; then
  ok "/data/log.txt proves persistence ($LINES start lines)"
else
  bad "/data/log.txt proves persistence (got: '${LINES:-0}' start lines, want: '2 or more'; delete and recreate the pod)"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 05 cleanup: namespace design is shared with other scenarios,
# so remove only this scenario's objects; drop the ns only when empty.
set -u

echo "🧹 Cleaning up scenario 05..."

kubectl delete pod data-writer -n design --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete pvc data-claim -n design --ignore-not-found 2>/dev/null || true

LEFT=$(kubectl get pods,deploy,ds,cronjob,job,pvc -n design --no-headers 2>/dev/null | wc -l | tr -d ' ')
if [ "${LEFT:-0}" = "0" ]; then
  kubectl delete namespace design --ignore-not-found 2>/dev/null || true
fi

echo "✅ Scenario 05 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
