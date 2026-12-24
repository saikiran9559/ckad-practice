#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# application-deployment/03-helm-release - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, removes everything setup created)

do_setup() {
# Scenario 03 setup: nothing to break here; the drill is driving helm.
# Setup only guarantees a clean slate: helm present, no release, no
# stale podinfo repo entry, namespace ready.
set -euo pipefail

echo "🔧 Setting up scenario 03: helm release..."

if ! command -v helm >/dev/null 2>&1; then
  echo "❌ ERROR: helm not found on this machine. Use the KillerCoda"
  echo "   kubeadm playground (helm preinstalled) or install helm first."
  exit 1
fi

kubectl create namespace deploy --dry-run=client -o yaml | kubectl apply -f -

# clean reruns: drop a previous release and the repo entry so the
# student performs every step themselves
helm uninstall frontend -n deploy 2>/dev/null || true
helm repo remove podinfo 2>/dev/null || true

# prove the slate is clean before calling it ready
if helm list -n deploy -q 2>/dev/null | grep -qx frontend; then
  echo "❌ ERROR: release 'frontend' still present in ns deploy; rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
helm version --short
helm list -n deploy
echo ""
echo "✅ Environment ready (helm present, no frontend release). Start your timer!"
}

do_verify() {
# Scenario 03 verifier: grade through helm itself and the chart's
# deterministic object name frontend-podinfo (never guessed labels).
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 03 ==="

if ! command -v helm >/dev/null 2>&1; then
  echo "❌ helm not found; cannot grade."
  exit 1
fi

STATUS=$(helm list -n deploy -f '^frontend$' -o json 2>/dev/null | tr ',' '\n' | grep '"status"' | cut -d'"' -f4)
check "release frontend is deployed"   "${STATUS:-}" "deployed"

REV=$(helm list -n deploy -f '^frontend$' -o json 2>/dev/null | tr ',' '\n' | grep '"revision"' | cut -d'"' -f4)
check "release at revision 2"          "${REV:-}" "2"

VALUES=$(helm get values frontend -n deploy 2>/dev/null)
if echo "$VALUES" | grep -Eq '^replicaCount:[[:space:]]*2$'; then
  ok "helm values carry replicaCount: 2"
else
  bad "helm values carry replicaCount: 2 (got: '$(echo "$VALUES" | grep replicaCount || echo '<none>')')"
fi
if echo "$VALUES" | grep -q 'v2 rollout'; then
  ok "helm values carry ui.message 'v2 rollout'"
else
  bad "helm values carry ui.message 'v2 rollout' (got: none in 'helm get values')"
fi

check "deployment frontend-podinfo 2 ready" "$(jp deploy frontend-podinfo -n deploy -o jsonpath='{.status.readyReplicas}')" "2"

MSG=$(jp deploy frontend-podinfo -n deploy -o jsonpath="{.spec.template.spec.containers[0].env[?(@.name=='PODINFO_UI_MESSAGE')].value}")
check "pod template env PODINFO_UI_MESSAGE" "${MSG:-}" "v2 rollout"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 03 cleanup: removes the release and the repo entry.
set -u

echo "🧹 Cleaning up scenario 03..."

helm uninstall frontend -n deploy 2>/dev/null || true
helm repo remove podinfo 2>/dev/null || true

# the deploy namespace is shared with the other scenarios; drop it only when empty
if [ -z "$(kubectl get deploy,svc -n deploy -o name 2>/dev/null)" ]; then
  kubectl delete namespace deploy --ignore-not-found 2>/dev/null || true
fi

echo "✅ Scenario 03 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
