#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# application-deployment/02-canary-split - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, removes everything setup created)

MARKER=/tmp/.02-canary-split-stable-uid

do_setup() {
# Scenario 02 setup: stable deployment + service selecting app=frontend.
# The student adds the canary deployment; nothing here is broken.
set -euo pipefail

echo "🔧 Setting up scenario 02: canary split..."

kubectl create namespace deploy --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete deployment app-canary -n deploy --ignore-not-found
kubectl delete deployment app-stable -n deploy --ignore-not-found
kubectl delete service app-svc -n deploy --ignore-not-found
rm -f "$MARKER"

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-stable
  namespace: deploy
spec:
  replicas: 4
  selector:
    matchLabels:
      app: frontend
      track: stable
  template:
    metadata:
      labels:
        app: frontend
        track: stable
    spec:
      containers:
      - name: app
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: v1
kind: Service
metadata:
  name: app-svc
  namespace: deploy
spec:
  type: ClusterIP
  selector:
    app: frontend
  ports:
  - port: 80
    targetPort: 80
EOF

kubectl rollout status deployment/app-stable -n deploy --timeout=180s

# prove the service already carries the 4 stable endpoints
EP=0
for i in $(seq 1 20); do
  EP=$(kubectl get endpoints app-svc -n deploy -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w | tr -d ' ')
  [ "$EP" = "4" ] && break
  sleep 3
done
if [ "$EP" != "4" ]; then
  echo "❌ ERROR: app-svc has '$EP' ready endpoints, expected 4."
  echo "   Check 'kubectl get endpoints app-svc -n deploy' and rerun setup."
  exit 1
fi

# remember the stable deployment's UID so verify can prove it was not recreated
kubectl get deploy app-stable -n deploy -o jsonpath='{.metadata.uid}' > "$MARKER"

echo ""
echo "📋 Current state:"
kubectl get deploy,svc,endpoints -n deploy
echo ""
echo "✅ Environment ready (app-svc has 4 stable endpoints). Start your timer!"
}

do_verify() {
# Scenario 02 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 02 ==="

# the canary itself
check "app-canary image nginx:1.29"       "$(jp deploy app-canary -n deploy -o jsonpath='{.spec.template.spec.containers[0].image}')" "nginx:1.29"
check "app-canary has 1 replica"          "$(jp deploy app-canary -n deploy -o jsonpath='{.spec.replicas}')" "1"
check "app-canary replica is ready"       "$(jp deploy app-canary -n deploy -o jsonpath='{.status.readyReplicas}')" "1"
check "canary pods labeled app=frontend"  "$(jp deploy app-canary -n deploy -o jsonpath='{.spec.template.metadata.labels.app}')" "frontend"
check "canary pods labeled track=canary"  "$(jp deploy app-canary -n deploy -o jsonpath='{.spec.template.metadata.labels.track}')" "canary"

# stable untouched (same object, same spec)
check "app-stable still 4 replicas"       "$(jp deploy app-stable -n deploy -o jsonpath='{.spec.replicas}')" "4"
check "app-stable still nginx:1.27"       "$(jp deploy app-stable -n deploy -o jsonpath='{.spec.template.spec.containers[0].image}')" "nginx:1.27"
WANT_UID=$(cat "$MARKER" 2>/dev/null)
if [ -z "$WANT_UID" ]; then
  bad "setup marker $MARKER missing; rerun 'bash lab.sh setup' before grading"
else
  check "app-stable not recreated (UID unchanged)" "$(jp deploy app-stable -n deploy -o jsonpath='{.metadata.uid}')" "$WANT_UID"
fi

# service untouched: selector must still be ONLY app=frontend
check "app-svc selector only app=frontend" "$(jp svc app-svc -n deploy -o jsonpath='{.spec.selector}')" '{"app":"frontend"}'

# the actual traffic pool: 4 stable + 1 canary
EP=$(jp endpoints app-svc -n deploy -o jsonpath='{.subsets[*].addresses[*].ip}' | wc -w | tr -d ' ')
check "app-svc has exactly 5 ready endpoints" "$EP" "5"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 02..."

kubectl delete deployment app-canary -n deploy --ignore-not-found 2>/dev/null || true
kubectl delete deployment app-stable -n deploy --ignore-not-found 2>/dev/null || true
kubectl delete service app-svc -n deploy --ignore-not-found 2>/dev/null || true
rm -f "$MARKER" || true

# the deploy namespace is shared with scenario 01; drop it only when empty
if [ -z "$(kubectl get deploy,svc -n deploy -o name 2>/dev/null)" ]; then
  kubectl delete namespace deploy --ignore-not-found 2>/dev/null || true
fi

echo "✅ Scenario 02 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
