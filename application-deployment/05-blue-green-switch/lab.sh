#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# application-deployment/05-blue-green-switch - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, removes everything setup created)

MARKER=/tmp/.05-blue-green-blue-uid

do_setup() {
# Scenario 05 setup: blue deployment serving behind shop-svc. The
# student ships green and flips the selector; nothing here is broken.
set -euo pipefail

echo "🔧 Setting up scenario 05: blue/green cutover..."

kubectl create namespace deploy --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete deployment app-green -n deploy --ignore-not-found
kubectl delete deployment app-blue -n deploy --ignore-not-found
kubectl delete service shop-svc -n deploy --ignore-not-found
rm -f "$MARKER"

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-blue
  namespace: deploy
spec:
  replicas: 2
  selector:
    matchLabels:
      app: shop
      version: blue
  template:
    metadata:
      labels:
        app: shop
        version: blue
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
  name: shop-svc
  namespace: deploy
spec:
  type: ClusterIP
  selector:
    app: shop
    version: blue
  ports:
  - port: 80
    targetPort: 80
EOF

kubectl rollout status deployment/app-blue -n deploy --timeout=180s

# prove the service carries the 2 blue endpoints before calling it ready
EP=0
for i in $(seq 1 20); do
  EP=$(kubectl get endpoints shop-svc -n deploy -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null | wc -w | tr -d ' ')
  [ "$EP" = "2" ] && break
  sleep 3
done
if [ "$EP" != "2" ]; then
  echo "❌ ERROR: shop-svc has '$EP' ready endpoints, expected 2."
  echo "   Check 'kubectl get endpoints shop-svc -n deploy' and rerun setup."
  exit 1
fi

# record app-blue's UID so verify can prove it was never recreated
kubectl get deploy app-blue -n deploy -o jsonpath='{.metadata.uid}' > "$MARKER"

echo ""
echo "📋 Current state:"
kubectl get deploy,svc,endpoints -n deploy
echo ""
echo "✅ Environment ready (blue serving behind shop-svc). Start your timer!"
}

do_verify() {
# Scenario 05 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 05 ==="

# green deployment to spec
check "app-green image is nginx:1.29"  "$(jp deploy app-green -n deploy -o jsonpath='{.spec.template.spec.containers[0].image}')" "nginx:1.29"
check "app-green 2 replicas ready"     "$(jp deploy app-green -n deploy -o jsonpath='{.status.readyReplicas}')" "2"
check "green pods label app=shop"      "$(jp deploy app-green -n deploy -o jsonpath='{.spec.template.metadata.labels.app}')" "shop"
check "green pods label version=green" "$(jp deploy app-green -n deploy -o jsonpath='{.spec.template.metadata.labels.version}')" "green"

# selector flipped, nothing else
check "shop-svc selector app=shop"       "$(jp svc shop-svc -n deploy -o jsonpath='{.spec.selector.app}')" "shop"
check "shop-svc selector version=green"  "$(jp svc shop-svc -n deploy -o jsonpath='{.spec.selector.version}')" "green"
SEL_KEYS=$(jp svc shop-svc -n deploy -o jsonpath='{.spec.selector}' | tr -cd ':' | wc -c | tr -d ' ')
check "shop-svc selector has exactly 2 keys" "$SEL_KEYS" "2"

# endpoints are exactly the green pod IPs (set comparison)
EP_IPS=$(jp endpoints shop-svc -n deploy -o jsonpath='{.subsets[*].addresses[*].ip}' | tr ' ' '\n' | sort | tr '\n' ' ')
GREEN_IPS=$(jp pods -n deploy -l version=green -o jsonpath='{.items[*].status.podIP}' | tr ' ' '\n' | sort | tr '\n' ' ')
if [ -n "$GREEN_IPS" ] && [ "$EP_IPS" = "$GREEN_IPS" ]; then
  ok "shop-svc endpoints match the green pod IPs"
else
  bad "shop-svc endpoints match the green pod IPs (got: '${EP_IPS:-<none>}', want: '${GREEN_IPS:-<none>}')"
fi

# blue untouched: same UID, same scale, same image
if [ -f "$MARKER" ]; then
  check "app-blue is the original object (UID)" "$(jp deploy app-blue -n deploy -o jsonpath='{.metadata.uid}')" "$(cat "$MARKER")"
else
  bad "app-blue is the original object (marker $MARKER missing; rerun setup before grading)"
fi
check "app-blue still 2 ready (rollback path alive)" "$(jp deploy app-blue -n deploy -o jsonpath='{.status.readyReplicas}')" "2"
check "app-blue still nginx:1.27"                    "$(jp deploy app-blue -n deploy -o jsonpath='{.spec.template.spec.containers[0].image}')" "nginx:1.27"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 05 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 05..."

kubectl delete deployment app-green -n deploy --ignore-not-found 2>/dev/null || true
kubectl delete deployment app-blue -n deploy --ignore-not-found 2>/dev/null || true
kubectl delete service shop-svc -n deploy --ignore-not-found 2>/dev/null || true
rm -f "$MARKER"

# the deploy namespace is shared with the other scenarios; drop it only when empty
if [ -z "$(kubectl get deploy,svc -n deploy -o name 2>/dev/null)" ]; then
  kubectl delete namespace deploy --ignore-not-found 2>/dev/null || true
fi

echo "✅ Scenario 05 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
