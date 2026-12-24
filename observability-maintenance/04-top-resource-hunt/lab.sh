#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# observability-maintenance/04-top-resource-hunt - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, removes everything setup created)

do_setup() {
# Scenario 04 setup: makes sure metrics-server answers, then plants
# three look-alike deployments where only stress-b burns CPU.
set -euo pipefail

echo "🔧 Setting up scenario 04: kubectl top resource hunt..."

# metrics-server: install only if the metrics API is not already served
if ! kubectl top nodes >/dev/null 2>&1; then
  echo "   metrics API not available, installing metrics-server..."
  kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
  # kubeadm playground kubelets use self-signed certs; without this flag
  # metrics-server never turns Ready
  kubectl patch deployment metrics-server -n kube-system --type=json \
    -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
  kubectl rollout status deployment/metrics-server -n kube-system --timeout=120s
fi

# wait for the APIService to actually serve (rollout done != API ready)
echo "   waiting for v1beta1.metrics.k8s.io to be Available..."
AVAILABLE=""
for _ in $(seq 1 24); do
  AVAILABLE=$(kubectl get apiservice v1beta1.metrics.k8s.io -o jsonpath='{.status.conditions[?(@.type=="Available")].status}' 2>/dev/null || true)
  [ "$AVAILABLE" = "True" ] && break
  sleep 5
done
if [ "$AVAILABLE" != "True" ]; then
  echo "❌ ERROR: metrics API never became Available; cannot run a kubectl top scenario."
  exit 1
fi

kubectl create namespace observe --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete deployment stress-a stress-b stress-c -n observe --ignore-not-found 2>/dev/null || true
rm -f /root/top-cpu-pod.txt /root/top-node.txt

for NAME in stress-a stress-c; do
kubectl apply -f - <<EOF
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ${NAME}
  namespace: observe
spec:
  replicas: 1
  selector:
    matchLabels:
      app: ${NAME}
  template:
    metadata:
      labels:
        app: ${NAME}
    spec:
      containers:
      - name: worker
        image: busybox:1.36
        command: ["sh", "-c", "sleep 3600"]
EOF
done

# the offender: a busy loop pegging one core (no sleep in the loop)
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: stress-b
  namespace: observe
spec:
  replicas: 1
  selector:
    matchLabels:
      app: stress-b
  template:
    metadata:
      labels:
        app: stress-b
    spec:
      containers:
      - name: worker
        image: busybox:1.36
        command: ["sh", "-c", "while true; do :; done"]
EOF

kubectl rollout status deployment/stress-a -n observe --timeout=120s
kubectl rollout status deployment/stress-b -n observe --timeout=120s
kubectl rollout status deployment/stress-c -n observe --timeout=120s

# prove the scenario: top must return rows for these pods (metrics lag ~30s)
echo "   waiting for pod metrics to appear (can take ~30-60s)..."
ROWS=0
for _ in $(seq 1 24); do
  ROWS=$(kubectl top pods -n observe --no-headers 2>/dev/null | grep -c '^stress-' || true)
  [ "${ROWS:-0}" -ge 3 ] && break
  sleep 5
done
if [ "${ROWS:-0}" -lt 3 ]; then
  echo "❌ ERROR: kubectl top never returned metrics for the stress pods; rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get deployment -n observe
echo ""
echo "✅ Environment ready (metrics flowing for the stress pods). Start your timer!"
}

do_verify() {
# Scenario 04 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 04 ==="

# answer file 1: the top CPU pod
ANSWER_POD=$(tr -d '[:space:]' < /root/top-cpu-pod.txt 2>/dev/null || true)
if [ -z "$ANSWER_POD" ]; then
  bad "/root/top-cpu-pod.txt missing or empty"
else
  ok "/root/top-cpu-pod.txt present"
  case "$ANSWER_POD" in
    stress-b-*) ok "recorded pod is a stress-b replica ($ANSWER_POD)" ;;
    *)          bad "recorded pod is not the CPU burner (got: '$ANSWER_POD', want: stress-b-*)" ;;
  esac
  check "recorded pod exists in observe" "$(jp pod "$ANSWER_POD" -n observe -o jsonpath='{.metadata.name}')" "$ANSWER_POD"
  # the lesson: the answer must match what kubectl top reports right now
  ACTUAL_TOP=$(kubectl top pods -n observe --no-headers 2>/dev/null | sort -k2 -nr | head -1 | awk '{print $1}')
  check "answer matches the live kubectl top ranking" "$ANSWER_POD" "${ACTUAL_TOP:-<no metrics>}"
fi

# answer file 2: the busiest node
ANSWER_NODE=$(tr -d '[:space:]' < /root/top-node.txt 2>/dev/null || true)
if [ -z "$ANSWER_NODE" ]; then
  bad "/root/top-node.txt missing or empty"
else
  ok "/root/top-node.txt present"
  check "recorded node exists" "$(jp node "$ANSWER_NODE" -o jsonpath='{.metadata.name}')" "$ANSWER_NODE"
  TOP_NODE=$(kubectl top node --no-headers 2>/dev/null | sort -k2 -nr | head -1 | awk '{print $1}')
  check "recorded node is the top CPU node" "$ANSWER_NODE" "${TOP_NODE:-<no metrics>}"
fi

# constraint: the deployments were observed, not touched
check "stress-b still 1 replica" "$(jp deployment stress-b -n observe -o jsonpath='{.spec.replicas}')" "1"
check "stress-b command untouched" "$(jp deployment stress-b -n observe -o jsonpath='{.spec.template.spec.containers[0].command[2]}')" "while true; do :; done"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 04 cleanup: removes the stress deployments (the CPU burner
# first) and the answer files. metrics-server is left installed on
# purpose: other scenarios and your own practice benefit from it, and
# removing it could break an unrelated drill mid-run.
set -u

echo "🧹 Cleaning up scenario 04..."

kubectl delete deployment stress-b -n observe --ignore-not-found 2>/dev/null || true
kubectl delete deployment stress-a stress-c -n observe --ignore-not-found 2>/dev/null || true
rm -f /root/top-cpu-pod.txt /root/top-node.txt

LEFT=$(kubectl get deploy,cronjob,pdb,pod -n observe --no-headers 2>/dev/null | wc -l | tr -d ' ')
if [ "${LEFT:-0}" = "0" ]; then
  kubectl delete namespace observe --ignore-not-found 2>/dev/null || true
  echo "   (namespace observe was empty, removed it too)"
else
  echo "   (namespace observe kept: other scenarios still have objects in it)"
fi

echo "   (metrics-server left installed; it is cluster infrastructure now)"
echo "✅ Scenario 04 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
