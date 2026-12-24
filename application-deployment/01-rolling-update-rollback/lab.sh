#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# application-deployment/01-rolling-update-rollback - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, removes everything setup created)

do_setup() {
# Scenario 01 setup: a plain healthy deployment at revision 1. The
# student drives the strategy change, good update, bad update, undo.
set -euo pipefail

echo "🔧 Setting up scenario 01: rolling update and rollback..."

kubectl create namespace deploy --dry-run=client -o yaml | kubectl apply -f -

# clean reruns: drop any previous attempt so revision counting restarts at 1
kubectl delete deployment web -n deploy --ignore-not-found

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: deploy
  labels:
    app: web
spec:
  replicas: 3
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
EOF

kubectl rollout status deployment/web -n deploy --timeout=180s

# prove the starting state before calling it ready
READY=$(kubectl get deploy web -n deploy -o jsonpath='{.status.readyReplicas}')
REV=$(kubectl get deploy web -n deploy -o jsonpath='{.metadata.annotations.deployment\.kubernetes\.io/revision}')
if [ "$READY" != "3" ] || [ "$REV" != "1" ]; then
  echo "❌ ERROR: expected 3 ready replicas at revision 1, got ready='$READY' revision='$REV'."
  echo "   Check 'kubectl get pods -n deploy' and rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get deploy,pods -n deploy
echo ""
echo "✅ Environment ready (web is Running at revision 1). Start your timer!"
}

do_verify() {
# Scenario 01 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 01 ==="

check "strategy type RollingUpdate" "$(jp deploy web -n deploy -o jsonpath='{.spec.strategy.type}')" "RollingUpdate"
check "maxSurge is 1"               "$(jp deploy web -n deploy -o jsonpath='{.spec.strategy.rollingUpdate.maxSurge}')" "1"
check "maxUnavailable is 0"         "$(jp deploy web -n deploy -o jsonpath='{.spec.strategy.rollingUpdate.maxUnavailable}')" "0"
check "image is nginx:1.29"         "$(jp deploy web -n deploy -o jsonpath='{.spec.template.spec.containers[0].image}')" "nginx:1.29"
check "3 replicas ready"            "$(jp deploy web -n deploy -o jsonpath='{.status.readyReplicas}')" "3"
check "3 replicas updated"          "$(jp deploy web -n deploy -o jsonpath='{.status.updatedReplicas}')" "3"

# the broken rollout + undo must have really happened:
# rev1 = setup, rev2 = 1.29, rev3 = bogus, rev4 = undo (back to 1.29)
REV=$(jp deploy web -n deploy -o jsonpath='{.metadata.annotations.deployment\.kubernetes\.io/revision}')
if [ "${REV:-0}" -ge 4 ] 2>/dev/null; then
  ok "revision history proves broken rollout + undo (revision $REV)"
else
  bad "revision history proves broken rollout + undo (got: '${REV:-<none>}', want: '>=4')"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 01..."

kubectl delete deployment web -n deploy --ignore-not-found 2>/dev/null || true

# the deploy namespace is shared with scenario 02; drop it only when empty
if [ -z "$(kubectl get deploy,svc -n deploy -o name 2>/dev/null)" ]; then
  kubectl delete namespace deploy --ignore-not-found 2>/dev/null || true
fi

echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
