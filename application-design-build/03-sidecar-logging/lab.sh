#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# application-design-build/03-sidecar-logging - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (removes only this scenario's objects)

do_setup() {
# Scenario 03 setup: a clean namespace. BUILD scenario, so setup only
# guarantees the pod the student must create does not already exist.
set -euo pipefail

echo "🔧 Setting up scenario 03: native sidecar log agent..."

kubectl create namespace design --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete pod app-with-sidecar -n design --ignore-not-found --force --grace-period=0 2>/dev/null || true

# native sidecars need v1.29+; fail loudly on an older playground
MINOR=$(kubectl version -o json 2>/dev/null | grep -o '"minor": *"[0-9]*' | head -1 | grep -o '[0-9]*$')
if [ -n "${MINOR:-}" ] && [ "$MINOR" -lt 29 ]; then
  echo "❌ ERROR: cluster is v1.$MINOR; native sidecars need v1.29+."
  exit 1
fi

# prove the slate is clean before declaring ready
if kubectl get pod app-with-sidecar -n design >/dev/null 2>&1; then
  echo "❌ ERROR: pod app-with-sidecar still exists in design; rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get pods -n design 2>/dev/null || true
echo ""
echo "✅ Environment ready (namespace design is clean). Start your timer!"
}

do_verify() {
# Scenario 03 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 03 ==="

check "pod app-with-sidecar is Running" "$(jp pod app-with-sidecar -n design -o jsonpath='{.status.phase}')" "Running"

# the sidecar must live under initContainers with restartPolicy Always;
# a second entry under containers tails the log too but misses the lesson
check "log-agent is an initContainer"              "$(jp pod app-with-sidecar -n design -o jsonpath='{.spec.initContainers[?(@.name=="log-agent")].name}')" "log-agent"
check "log-agent restartPolicy is Always"          "$(jp pod app-with-sidecar -n design -o jsonpath='{.spec.initContainers[?(@.name=="log-agent")].restartPolicy}')" "Always"
check "log-agent image is busybox:1.36"            "$(jp pod app-with-sidecar -n design -o jsonpath='{.spec.initContainers[?(@.name=="log-agent")].image}')" "busybox:1.36"
check "app image is busybox:1.36"                  "$(jp pod app-with-sidecar -n design -o jsonpath='{.spec.containers[?(@.name=="app")].image}')" "busybox:1.36"

check "app mounts logs at /var/log/app"            "$(jp pod app-with-sidecar -n design -o jsonpath='{.spec.containers[?(@.name=="app")].volumeMounts[?(@.name=="logs")].mountPath}')" "/var/log/app"
check "log-agent mounts logs at /var/log/app"      "$(jp pod app-with-sidecar -n design -o jsonpath='{.spec.initContainers[?(@.name=="log-agent")].volumeMounts[?(@.name=="logs")].mountPath}')" "/var/log/app"

# emptyDir serializes as {} so probe for the key's presence instead
if kubectl get pod app-with-sidecar -n design -o jsonpath='{.spec.volumes[?(@.name=="logs")]}' 2>/dev/null | grep -q 'emptyDir'; then
  ok "volume logs is an emptyDir"
else
  bad "volume logs is an emptyDir (got: '$(jp pod app-with-sidecar -n design -o jsonpath='{.spec.volumes[?(@.name=="logs")]}')', want: 'emptyDir')"
fi

# the point of the sidecar: the file log becomes visible via kubectl logs
sleep 3
if kubectl logs app-with-sidecar -c log-agent -n design 2>/dev/null | grep -q "request handled"; then
  ok "log-agent streams 'request handled' lines"
else
  bad "log-agent streams 'request handled' lines (got: no matching log output)"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 03 cleanup: namespace design is shared with other scenarios,
# so remove only this scenario's objects; drop the ns only when empty.
set -u

echo "🧹 Cleaning up scenario 03..."

kubectl delete pod app-with-sidecar -n design --ignore-not-found --force --grace-period=0 2>/dev/null || true

LEFT=$(kubectl get pods,deploy,ds,cronjob,job,pvc -n design --no-headers 2>/dev/null | wc -l | tr -d ' ')
if [ "${LEFT:-0}" = "0" ]; then
  kubectl delete namespace design --ignore-not-found 2>/dev/null || true
fi

echo "✅ Scenario 03 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
