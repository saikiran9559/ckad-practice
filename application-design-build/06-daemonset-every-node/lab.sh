#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# application-design-build/06-daemonset-every-node - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (removes only this scenario's objects)

do_setup() {
# Scenario 06 setup: a clean namespace. BUILD scenario, so setup only
# guarantees the DaemonSet the student must create does not exist.
set -euo pipefail

echo "🔧 Setting up scenario 06: DaemonSet on every node..."

kubectl create namespace design --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete daemonset node-monitor -n design --ignore-not-found 2>/dev/null || true

# the lesson needs the control-plane taint in place; fail loudly if a
# previous exercise removed it
if ! kubectl get nodes -o jsonpath='{range .items[*]}{.spec.taints[*].key}{"\n"}{end}' | grep -q 'node-role.kubernetes.io/control-plane'; then
  echo "❌ ERROR: no node carries the control-plane NoSchedule taint, so the"
  echo "   toleration part of this task cannot be graded. Restore it with:"
  echo "   kubectl taint node <cp-node> node-role.kubernetes.io/control-plane:NoSchedule"
  exit 1
fi

# prove the slate is clean before declaring ready
if kubectl get daemonset node-monitor -n design >/dev/null 2>&1; then
  echo "❌ ERROR: daemonset node-monitor still exists in design; rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get nodes
kubectl get ds -n design 2>/dev/null || true
echo ""
echo "✅ Environment ready (namespace design is clean). Start your timer!"
}

do_verify() {
# Scenario 06 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 06 ==="

NODES=$(kubectl get nodes --no-headers 2>/dev/null | wc -l | tr -d ' ')

check "DaemonSet image is busybox:1.36"  "$(jp ds node-monitor -n design -o jsonpath='{.spec.template.spec.containers[0].image}')" "busybox:1.36"
check "desired pods = node count"        "$(jp ds node-monitor -n design -o jsonpath='{.status.desiredNumberScheduled}')" "$NODES"
check "ready pods = node count"          "$(jp ds node-monitor -n design -o jsonpath='{.status.numberReady}')" "$NODES"

# the toleration is the lesson: without it the control-plane node gets
# no pod and desired would be nodes-1
TOL_KEY=$(jp ds node-monitor -n design -o jsonpath='{.spec.template.spec.tolerations[?(@.key=="node-role.kubernetes.io/control-plane")].key}')
TOL_EFF=$(jp ds node-monitor -n design -o jsonpath='{.spec.template.spec.tolerations[?(@.key=="node-role.kubernetes.io/control-plane")].effect}')
TOL_OP=$(jp ds node-monitor -n design -o jsonpath='{.spec.template.spec.tolerations[?(@.key=="node-role.kubernetes.io/control-plane")].operator}')
check "toleration key present"           "$TOL_KEY" "node-role.kubernetes.io/control-plane"
check "toleration effect NoSchedule"     "$TOL_EFF" "NoSchedule"
check "toleration operator Exists"       "$TOL_OP"  "Exists"

# the taint must still be on the node; untainting is the lazy bypass
if kubectl get nodes -o jsonpath='{range .items[*]}{.spec.taints[*].key}{"\n"}{end}' | grep -q 'node-role.kubernetes.io/control-plane'; then
  ok "control-plane taint still in place (not bypassed by untainting)"
else
  bad "control-plane taint still in place (got: 'taint removed', want: 'taint present')"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 06 cleanup: namespace design is shared with other scenarios,
# so remove only this scenario's objects; drop the ns only when empty.
set -u

echo "🧹 Cleaning up scenario 06..."

kubectl delete daemonset node-monitor -n design --ignore-not-found 2>/dev/null || true

LEFT=$(kubectl get pods,deploy,ds,cronjob,job,pvc -n design --no-headers 2>/dev/null | wc -l | tr -d ' ')
if [ "${LEFT:-0}" = "0" ]; then
  kubectl delete namespace design --ignore-not-found 2>/dev/null || true
fi

echo "✅ Scenario 06 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
