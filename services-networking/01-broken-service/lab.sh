#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# services-networking/01-broken-service - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset)

do_setup() {
# Scenario 01 setup: healthy deployment, but the service in front of it
# carries two deliberate faults (wrong selector, wrong targetPort).
set -euo pipefail

echo "🔧 Setting up scenario 01: broken service..."

kubectl create namespace netfix --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete svc web-svc -n netfix --ignore-not-found 2>/dev/null || true
kubectl delete deployment web -n netfix --ignore-not-found 2>/dev/null || true
kubectl delete pod tester -n netfix --ignore-not-found --force --grace-period=0 2>/dev/null || true
rm -f /tmp/.01-broken-service-web-uid

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: netfix
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Pod
metadata:
  name: tester
  namespace: netfix
spec:
  containers:
  - name: tester
    image: busybox:1.36
    command: ["sh", "-c", "sleep 3600"]
EOF

kubectl rollout status deployment/web -n netfix --timeout=120s
kubectl wait --for=condition=Ready pod/tester -n netfix --timeout=120s

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: web-svc
  namespace: netfix
spec:
  type: ClusterIP
  selector:
    app: web-frontend          # FAULT 1: pods are labelled app=web
  ports:
  - port: 80
    targetPort: 8080           # FAULT 2: nginx listens on 80
EOF

# record the deployment UID so verify can prove it was left alone
kubectl get deployment web -n netfix -o jsonpath='{.metadata.uid}' \
  > /tmp/.01-broken-service-web-uid

# prove the fault landed before calling it ready
sleep 2
EP=$(kubectl get endpoints web-svc -n netfix -o jsonpath='{.subsets}' 2>/dev/null)
if [ -n "$EP" ]; then
  echo "❌ ERROR: web-svc unexpectedly has endpoints; the fault did not land. Rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get deploy,pod,svc,endpoints -n netfix
echo ""
echo "✅ Environment ready (service confirmed to have no endpoints). Start your timer!"
}

do_verify() {
# Scenario 01 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 01 ==="

check "web-svc selector is app=web"  "$(jp svc web-svc -n netfix -o jsonpath='{.spec.selector.app}')" "web"
check "web-svc targetPort is 80"     "$(jp svc web-svc -n netfix -o jsonpath='{.spec.ports[0].targetPort}')" "80"
check "web-svc still serves port 80" "$(jp svc web-svc -n netfix -o jsonpath='{.spec.ports[0].port}')" "80"

EP_COUNT=$(jp endpoints web-svc -n netfix -o jsonpath='{.subsets[0].addresses[*].ip}' | wc -w | tr -d ' ')
check "web-svc has 2 endpoint addresses" "$EP_COUNT" "2"

WANT_UID=$(cat /tmp/.01-broken-service-web-uid 2>/dev/null)
GOT_UID=$(jp deployment web -n netfix -o jsonpath='{.metadata.uid}')
if [ -n "$WANT_UID" ]; then
  check "deployment web untouched (same UID)" "$GOT_UID" "$WANT_UID"
else
  bad "deployment UID marker missing; rerun 'bash lab.sh setup' before solving"
fi

if kubectl exec tester -n netfix -- wget -qO- --timeout=3 \
     http://web-svc.netfix.svc.cluster.local 2>/dev/null | grep -q "Welcome to nginx"; then
  ok "tester reaches the app through web-svc (nginx welcome page)"
else
  bad "tester cannot fetch the nginx welcome page through web-svc"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 01..."

kubectl delete svc web-svc -n netfix --ignore-not-found 2>/dev/null || true
kubectl delete deployment web -n netfix --ignore-not-found 2>/dev/null || true
kubectl delete pod tester -n netfix --ignore-not-found --force --grace-period=0 2>/dev/null || true
# the netfix namespace is shared with scenario 04; drop it only when empty
if [ -z "$(kubectl get deploy,pods,svc -n netfix -o name 2>/dev/null)" ]; then
  kubectl delete namespace netfix --ignore-not-found 2>/dev/null || true
fi
rm -f /tmp/.01-broken-service-web-uid || true

echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
