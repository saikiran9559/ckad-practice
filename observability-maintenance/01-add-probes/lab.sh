#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# observability-maintenance/01-add-probes - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, removes everything setup created)

do_setup() {
# Scenario 01 setup: a healthy nginx deployment that ships with NO
# probes at all; the student adds the dictated readiness/liveness pair.
set -euo pipefail

echo "🔧 Setting up scenario 01: deployment without probes..."

kubectl create namespace observe --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete deployment api -n observe --ignore-not-found 2>/dev/null || true

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: observe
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
        image: nginx:1.27
        ports:
        - containerPort: 80
EOF

kubectl rollout status deployment/api -n observe --timeout=120s

# prove the planted state: the container must have NO probes yet
RP=$(kubectl get deployment api -n observe -o jsonpath='{.spec.template.spec.containers[0].readinessProbe}')
LP=$(kubectl get deployment api -n observe -o jsonpath='{.spec.template.spec.containers[0].livenessProbe}')
if [ -n "$RP" ] || [ -n "$LP" ]; then
  echo "❌ ERROR: deployment api already carries probes; setup did not plant a clean state. Rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get deployment,pod -n observe
echo ""
echo "✅ Environment ready (deployment api running, no probes). Start your timer!"
}

do_verify() {
# Scenario 01 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 01 ==="

check "readinessProbe httpGet path /"      "$(jp deployment api -n observe -o jsonpath='{.spec.template.spec.containers[0].readinessProbe.httpGet.path}')" "/"
check "readinessProbe httpGet port 80"     "$(jp deployment api -n observe -o jsonpath='{.spec.template.spec.containers[0].readinessProbe.httpGet.port}')" "80"
check "readinessProbe initialDelaySeconds 5"  "$(jp deployment api -n observe -o jsonpath='{.spec.template.spec.containers[0].readinessProbe.initialDelaySeconds}')" "5"
check "readinessProbe periodSeconds 10"    "$(jp deployment api -n observe -o jsonpath='{.spec.template.spec.containers[0].readinessProbe.periodSeconds}')" "10"

check "livenessProbe tcpSocket port 80"    "$(jp deployment api -n observe -o jsonpath='{.spec.template.spec.containers[0].livenessProbe.tcpSocket.port}')" "80"
check "livenessProbe initialDelaySeconds 15" "$(jp deployment api -n observe -o jsonpath='{.spec.template.spec.containers[0].livenessProbe.initialDelaySeconds}')" "15"
check "livenessProbe periodSeconds 20"     "$(jp deployment api -n observe -o jsonpath='{.spec.template.spec.containers[0].livenessProbe.periodSeconds}')" "20"

# constraints: image, container name, replicas untouched
check "image still nginx:1.27"             "$(jp deployment api -n observe -o jsonpath='{.spec.template.spec.containers[0].image}')" "nginx:1.27"
check "container still named api"          "$(jp deployment api -n observe -o jsonpath='{.spec.template.spec.containers[0].name}')" "api"
check "deployment has 2 ready replicas"    "$(jp deployment api -n observe -o jsonpath='{.status.readyReplicas}')" "2"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 01..."

kubectl delete deployment api -n observe --ignore-not-found 2>/dev/null || true
# the observe namespace is shared with scenarios 02-04; drop it only when empty
if [ -z "$(kubectl get deploy,pods,cronjob -n observe -o name 2>/dev/null)" ]; then
  kubectl delete namespace observe --ignore-not-found 2>/dev/null || true
fi

echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
