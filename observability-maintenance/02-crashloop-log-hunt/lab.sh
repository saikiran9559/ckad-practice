#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# observability-maintenance/02-crashloop-log-hunt - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, removes everything setup created)

do_setup() {
# Scenario 02 setup: a deployment whose startup script needs DB_HOST
# but ships with NO env vars, so the container exits 1 and crash loops.
set -euo pipefail

echo "🔧 Setting up scenario 02: crash looping payment service..."

kubectl create namespace observe --dry-run=client -o yaml | kubectl apply -f -

# clean reruns: stale deployment AND a stale answer file must both go
kubectl delete deployment payment -n observe --ignore-not-found 2>/dev/null || true
sudo rm -f /root/payment-error.txt 2>/dev/null || rm -f /root/payment-error.txt || true

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: payment
  namespace: observe
spec:
  replicas: 1
  selector:
    matchLabels:
      app: payment
  template:
    metadata:
      labels:
        app: payment
    spec:
      containers:
      - name: payment
        image: busybox:1.36
        command:
        - sh
        - -c
        - 'if [ -z "$DB_HOST" ]; then echo "FATAL: DB_HOST not set" >&2; exit 1; fi; echo "payment service connected to $DB_HOST"; while true; do sleep 5; done'
EOF

# prove the fault landed: wait until the container has crashed at least
# once (restartCount >= 1) or sits in CrashLoopBackOff/Error
echo "waiting for the crash to show..."
CONFIRMED=""
for _ in $(seq 1 30); do
  RESTARTS=$(kubectl get pods -n observe -l app=payment -o jsonpath='{.items[0].status.containerStatuses[0].restartCount}' 2>/dev/null || echo "")
  REASON=$(kubectl get pods -n observe -l app=payment -o jsonpath='{.items[0].status.containerStatuses[0].state.waiting.reason}' 2>/dev/null || echo "")
  if [ "${RESTARTS:-0}" -ge 1 ] 2>/dev/null || [ "$REASON" = "CrashLoopBackOff" ] || [ "$REASON" = "Error" ]; then
    CONFIRMED=yes
    break
  fi
  sleep 3
done
if [ -z "$CONFIRMED" ]; then
  echo "❌ ERROR: payment pod never showed a crash (restarts: '${RESTARTS:-?}', reason: '${REASON:-?}')."
  echo "   The fault did not land; check 'kubectl get pods -n observe' and rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get deployment,pod -n observe
echo ""
echo "✅ Environment ready (payment confirmed crashing). Start your timer!"
}

do_verify() {
# Scenario 02 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 02 ==="

WANT_LINE='FATAL: DB_HOST not set'

# part a: the extracted log line, verbatim and nothing else
if [ -f /root/payment-error.txt ]; then
  CONTENT=$(tr -d '\n' < /root/payment-error.txt)
  check "/root/payment-error.txt holds the exact error line" "$CONTENT" "$WANT_LINE"
else
  bad "/root/payment-error.txt exists (got: missing)"
fi

# part b: env fix on the deployment, not on the script
check "deployment env DB_HOST set" \
  "$(jp deployment payment -n observe -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="DB_HOST")].value}')" \
  "mysql.observe.svc.cluster.local"

check "deployment payment has 1 ready replica" \
  "$(jp deployment payment -n observe -o jsonpath='{.status.readyReplicas}')" "1"

# the fixed template must have produced a FRESH pod: find the Ready pod
# and demand 0 restarts (a patched-in-place crash survivor would carry
# its restart count with it)
POD=$(jp pods -n observe -l app=payment \
  -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.conditions[?(@.type=="Ready")].status}{"\n"}{end}' \
  | awk '$2=="True"{print $1; exit}')
if [ -n "$POD" ]; then
  check "current pod ($POD) has 0 restarts" \
    "$(jp pod "$POD" -n observe -o jsonpath='{.status.containerStatuses[0].restartCount}')" "0"
else
  bad "a Ready payment pod exists (got: none Ready)"
fi

# the lesson guard: the command must be untouched; fixing the script
# instead of the env bypasses the point of the task
CMD=$(jp deployment payment -n observe -o jsonpath='{.spec.template.spec.containers[0].command}')
if printf '%s' "$CMD" | grep -qF "$WANT_LINE"; then
  ok "container command untouched (still checks DB_HOST)"
else
  bad "container command untouched (the FATAL guard is gone; fix the env, not the script)"
fi

check "image still busybox:1.36" \
  "$(jp deployment payment -n observe -o jsonpath='{.spec.template.spec.containers[0].image}')" "busybox:1.36"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 02..."

kubectl delete deployment payment -n observe --ignore-not-found 2>/dev/null || true
# the observe namespace is shared with scenarios 01, 03 and 04; drop it only when empty
if [ -z "$(kubectl get deploy,pods,cronjob -n observe -o name 2>/dev/null)" ]; then
  kubectl delete namespace observe --ignore-not-found 2>/dev/null || true
fi
sudo rm -f /root/payment-error.txt 2>/dev/null || rm -f /root/payment-error.txt || true

echo "✅ Scenario 02 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
