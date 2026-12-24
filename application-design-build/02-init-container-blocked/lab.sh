#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# application-design-build/02-init-container-blocked - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

MARKER=/tmp/.ckad-adb-02-poduid

do_setup() {
# Scenario 02 setup: the pod's volume references ConfigMap app-config,
# but the ConfigMap is planted under the WRONG name app-cfg, so the
# kubelet can never mount the volume and the pod sticks in Pending
# with FailedMount events.
set -euo pipefail

echo "🔧 Setting up scenario 02: blocked init container..."

kubectl create namespace design --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete pod web-app -n design --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete configmap app-config app-cfg -n design --ignore-not-found 2>/dev/null || true
rm -f "$MARKER"

# FAULT: the name the pod wants is app-config; this is app-cfg
kubectl create configmap app-cfg -n design --from-literal=app.properties=mode=production

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: web-app
  namespace: design
spec:
  initContainers:
  - name: init-config
    image: busybox:1.36
    command: ["sh", "-c", "cp /config/app.properties /shared/app.properties"]
    volumeMounts:
    - name: config
      mountPath: /config
    - name: shared
      mountPath: /shared
  containers:
  - name: web
    image: nginx:1.27
    volumeMounts:
    - name: shared
      mountPath: /usr/share/nginx/config
  volumes:
  - name: config
    configMap:
      name: app-config
  - name: shared
    emptyDir: {}
EOF

# record the pod UID so the verifier can prove it was not recreated
kubectl get pod web-app -n design -o jsonpath='{.metadata.uid}' > "$MARKER"

# prove the fault landed before calling it ready
sleep 5
PHASE=$(kubectl get pod web-app -n design -o jsonpath='{.status.phase}')
if [ "$PHASE" = "Running" ]; then
  echo "❌ ERROR: web-app is Running; the fault did not land. Rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get pod,configmap -n design
echo ""
echo "✅ Environment ready (pod confirmed stuck). Start your timer!"
}

do_verify() {
# Scenario 02 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 02 ==="

check "ConfigMap app-config has the right data" "$(jp configmap app-config -n design -o jsonpath='{.data.app\.properties}')" "mode=production"
check "pod web-app is Running"                  "$(jp pod web-app -n design -o jsonpath='{.status.phase}')" "Running"
check "init-config terminated Completed"        "$(jp pod web-app -n design -o jsonpath='{.status.initContainerStatuses[0].state.terminated.reason}')" "Completed"

# the lesson: the pod must recover in place, not be recreated
WANT_UID=$(cat "$MARKER" 2>/dev/null)
if [ -z "$WANT_UID" ]; then
  bad "original pod untouched (marker $MARKER missing; rerun setup before solving)"
else
  check "original pod untouched (same UID)" "$(jp pod web-app -n design -o jsonpath='{.metadata.uid}')" "$WANT_UID"
fi

if kubectl get configmap app-cfg -n design >/dev/null 2>&1; then
  ok "ConfigMap app-cfg still present"
else
  bad "ConfigMap app-cfg still present (got: '<missing>', want: 'present')"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 02..."

kubectl delete pod web-app -n design --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete configmap app-config app-cfg -n design --ignore-not-found 2>/dev/null || true
# the design namespace is shared with scenarios 01 and 03-06; drop it only when empty
if [ -z "$(kubectl get cronjob,job,pods,deploy,ds,pvc -n design -o name 2>/dev/null)" ]; then
  kubectl delete namespace design --ignore-not-found 2>/dev/null || true
fi
rm -f "$MARKER"

echo "✅ Scenario 02 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
