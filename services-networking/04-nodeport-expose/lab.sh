#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# services-networking/04-nodeport-expose - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (remove this scenario's objects; ns netfix is
#                              shared with scenario 01 and only deleted when empty)

do_setup() {
# Scenario 04 setup: a healthy deployment with no service in front of it.
set -euo pipefail

echo "🔧 Setting up scenario 04: NodePort expose..."

kubectl create namespace netfix --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete svc portal-svc -n netfix --ignore-not-found 2>/dev/null || true
kubectl delete deployment portal -n netfix --ignore-not-found 2>/dev/null || true

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: portal
  namespace: netfix
spec:
  replicas: 2
  selector:
    matchLabels:
      app: portal
  template:
    metadata:
      labels:
        app: portal
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports:
        - containerPort: 80
EOF

kubectl rollout status deployment/portal -n netfix --timeout=120s

# prove the starting state: deployment up, no service yet
if kubectl get svc portal-svc -n netfix >/dev/null 2>&1; then
  echo "❌ ERROR: portal-svc already exists; rerun setup to reset."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get deploy,pod -n netfix -l app=portal
echo ""
echo "✅ Environment ready (portal deployment running, not exposed). Start your timer!"
}

do_verify() {
# Scenario 04 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 04 ==="

check "portal-svc type is NodePort"   "$(jp svc portal-svc -n netfix -o jsonpath='{.spec.type}')" "NodePort"
check "portal-svc port is 80"         "$(jp svc portal-svc -n netfix -o jsonpath='{.spec.ports[0].port}')" "80"
check "portal-svc targetPort is 80"   "$(jp svc portal-svc -n netfix -o jsonpath='{.spec.ports[0].targetPort}')" "80"
check "portal-svc nodePort is 30080"  "$(jp svc portal-svc -n netfix -o jsonpath='{.spec.ports[0].nodePort}')" "30080"
check "portal-svc selector is app=portal" "$(jp svc portal-svc -n netfix -o jsonpath='{.spec.selector.app}')" "portal"

EP_COUNT=$(jp endpoints portal-svc -n netfix -o jsonpath='{.subsets[0].addresses[*].ip}' | wc -w | tr -d ' ')
check "portal-svc has 2 endpoint addresses" "$EP_COUNT" "2"

HTTP_OK=0
for i in $(seq 1 5); do
  curl -s --max-time 3 http://127.0.0.1:30080 2>/dev/null | grep -q "Welcome to nginx" && { HTTP_OK=1; break; }
  sleep 2
done
[ "$HTTP_OK" = "1" ] && ok "app answers on NodePort 30080 (nginx welcome page)" \
                     || bad "nothing answers on http://127.0.0.1:30080"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 04 cleanup: removes only this scenario's objects; the netfix
# namespace is shared with scenario 01, so delete it only when empty.
set -u

echo "🧹 Cleaning up scenario 04..."

kubectl delete svc portal-svc -n netfix --ignore-not-found 2>/dev/null || true
kubectl delete deployment portal -n netfix --ignore-not-found 2>/dev/null || true

LEFT=$(kubectl get deploy,pod,svc -n netfix --no-headers 2>/dev/null | wc -l | tr -d ' ')
if [ "$LEFT" = "0" ]; then
  kubectl delete namespace netfix --ignore-not-found 2>/dev/null || true
  echo "   netfix namespace empty; removed."
else
  echo "   netfix namespace kept (scenario 01 objects still in it)."
fi

echo "✅ Scenario 04 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
