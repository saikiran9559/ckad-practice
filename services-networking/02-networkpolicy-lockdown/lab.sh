#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# services-networking/02-networkpolicy-lockdown - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset)

do_setup() {
# Scenario 02 setup: three labelled pods, wide-open traffic, no policies.
# The student builds the lockdown; setup only proves the baseline works.
set -euo pipefail

echo "🔧 Setting up scenario 02: NetworkPolicy lockdown..."

kubectl create namespace netpol --dry-run=client -o yaml | kubectl apply -f -

# clean reruns: wipe pods AND any policies from a previous attempt
kubectl delete networkpolicy --all -n netpol 2>/dev/null || true
kubectl delete pod db backend frontend -n netpol --ignore-not-found --force --grace-period=0 2>/dev/null || true
rm -f /tmp/.02-networkpolicy-lockdown-dbip

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: db
  namespace: netpol
  labels:
    role: db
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
  name: backend
  namespace: netpol
  labels:
    role: backend
spec:
  containers:
  - name: main
    image: busybox:1.36
    command: ["sh", "-c", "sleep 3600"]
---
apiVersion: v1
kind: Pod
metadata:
  name: frontend
  namespace: netpol
  labels:
    role: frontend
spec:
  containers:
  - name: main
    image: busybox:1.36
    command: ["sh", "-c", "sleep 3600"]
EOF

kubectl wait --for=condition=Ready pod/db pod/backend pod/frontend -n netpol --timeout=120s

DBIP=$(kubectl get pod db -n netpol -o jsonpath='{.status.podIP}')
echo "$DBIP" > /tmp/.02-networkpolicy-lockdown-dbip

# prove the baseline before calling it ready: with no policies in place,
# backend must reach db; otherwise the CNI is not doing pod networking
if ! kubectl exec backend -n netpol -- wget -qO- --timeout=3 "http://$DBIP" >/dev/null 2>&1; then
  echo "❌ ERROR: backend cannot reach db ($DBIP) even WITHOUT policies."
  echo "   Pod networking is broken on this playground; fix that first."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get pods -n netpol -o wide --show-labels
kubectl get networkpolicy -n netpol
echo ""
echo "✅ Environment ready (baseline traffic confirmed open). Start your timer!"
}

do_verify() {
# Scenario 02 verifier: grades the policy SPECS and the LIVE traffic.
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 02 ==="

# --- default-deny-ingress spec ---
if jp networkpolicy default-deny-ingress -n netpol -o name >/dev/null; then
  ok "policy default-deny-ingress exists"
  check "default-deny: podSelector empty (selects all pods)" \
    "$(jp networkpolicy default-deny-ingress -n netpol -o jsonpath='{.spec.podSelector}')" "{}"
  check "default-deny: policyTypes is [Ingress]" \
    "$(jp networkpolicy default-deny-ingress -n netpol -o jsonpath='{.spec.policyTypes[*]}')" "Ingress"
  ING=$(jp networkpolicy default-deny-ingress -n netpol -o jsonpath='{.spec.ingress}')
  if [ -z "$ING" ]; then
    ok "default-deny: no ingress rules (allows nothing)"
  else
    bad "default-deny: ingress rules present, should be none (got: '$ING')"
  fi
else
  bad "policy default-deny-ingress missing in ns netpol"
fi

# --- allow-backend-to-db spec ---
if jp networkpolicy allow-backend-to-db -n netpol -o name >/dev/null; then
  ok "policy allow-backend-to-db exists"
  check "allow: targets role=db pods" \
    "$(jp networkpolicy allow-backend-to-db -n netpol -o jsonpath='{.spec.podSelector.matchLabels.role}')" "db"
  check "allow: from pods role=backend" \
    "$(jp networkpolicy allow-backend-to-db -n netpol -o jsonpath='{.spec.ingress[0].from[0].podSelector.matchLabels.role}')" "backend"
  check "allow: port 80" \
    "$(jp networkpolicy allow-backend-to-db -n netpol -o jsonpath='{.spec.ingress[0].ports[0].port}')" "80"
  PROTO=$(jp networkpolicy allow-backend-to-db -n netpol -o jsonpath='{.spec.ingress[0].ports[0].protocol}')
  case "$PROTO" in
    TCP|"") ok "allow: protocol TCP" ;;
    *)      bad "allow: protocol TCP (got: '$PROTO')" ;;
  esac
  NSSEL=$(jp networkpolicy allow-backend-to-db -n netpol -o jsonpath='{.spec.ingress[0].from[0].namespaceSelector}')
  if [ -z "$NSSEL" ]; then
    ok "allow: no namespaceSelector (same-namespace only)"
  else
    bad "allow: unexpected namespaceSelector widens the source (got: '$NSSEL')"
  fi
else
  bad "policy allow-backend-to-db missing in ns netpol"
fi

# --- labels untouched ---
check "pod db still labelled role=db"             "$(jp pod db -n netpol -o jsonpath='{.metadata.labels.role}')" "db"
check "pod backend still labelled role=backend"   "$(jp pod backend -n netpol -o jsonpath='{.metadata.labels.role}')" "backend"
check "pod frontend still labelled role=frontend" "$(jp pod frontend -n netpol -o jsonpath='{.metadata.labels.role}')" "frontend"

# --- live traffic ---
DBIP=$(jp pod db -n netpol -o jsonpath='{.status.podIP}')
[ -z "$DBIP" ] && DBIP=$(cat /tmp/.02-networkpolicy-lockdown-dbip 2>/dev/null)
if [ -z "$DBIP" ]; then
  bad "cannot determine db pod IP; is the db pod running?"
else
  if kubectl exec backend -n netpol -- wget -qO- --timeout=3 "http://$DBIP" >/dev/null 2>&1; then
    ok "live: backend -> db on port 80 still works"
  else
    bad "live: backend -> db blocked; the allow policy is not matching"
  fi
  if kubectl exec frontend -n netpol -- wget -qO- --timeout=3 "http://$DBIP" >/dev/null 2>&1; then
    bad "live: frontend -> db still works; the deny is not enforced"
  else
    ok "live: frontend -> db is blocked"
  fi
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 02..."

kubectl delete networkpolicy --all -n netpol 2>/dev/null || true
kubectl delete pod db backend frontend -n netpol --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete namespace netpol --ignore-not-found 2>/dev/null || true
rm -f /tmp/.02-networkpolicy-lockdown-dbip || true

echo "✅ Scenario 02 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
