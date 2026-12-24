#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# environment-config-security/01-config-secret-securitycontext - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset)

do_setup() {
# Scenario 01 setup: build scenario, so setup only provides a clean
# empty namespace; the student creates every object.
set -euo pipefail

echo "🔧 Setting up scenario 01: config, secret, securityContext..."

kubectl create namespace secure-app --dry-run=client -o yaml | kubectl apply -f -

# clean reruns: remove anything a previous attempt created
kubectl delete pod settings-pod -n secure-app --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete configmap app-settings -n secure-app --ignore-not-found 2>/dev/null || true
kubectl delete secret db-creds -n secure-app --ignore-not-found 2>/dev/null || true

# prove the slate is clean before declaring ready
for KIND in "pod settings-pod" "configmap app-settings" "secret db-creds"; do
  if kubectl get $KIND -n secure-app >/dev/null 2>&1; then
    echo "❌ ERROR: $KIND still present in secure-app after cleanup; rerun setup."
    exit 1
  fi
done

echo ""
echo "📋 Current state:"
kubectl get all,configmap,secret -n secure-app 2>/dev/null | grep -v "kube-root-ca" || true
echo ""
echo "✅ Environment ready. Start your timer!"
}

do_verify() {
# Scenario 01 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 01 ==="

# configmap keys graded exactly
check "ConfigMap APP_MODE=production" "$(jp configmap app-settings -n secure-app -o jsonpath='{.data.APP_MODE}')" "production"
check "ConfigMap APP_TIMEOUT=30"      "$(jp configmap app-settings -n secure-app -o jsonpath='{.data.APP_TIMEOUT}')" "30"

# secret decoded values graded exactly
check "Secret username decodes to admin"    "$(jp secret db-creds -n secure-app -o jsonpath='{.data.username}' | base64 -d 2>/dev/null)" "admin"
check "Secret password decodes to S3cretPw" "$(jp secret db-creds -n secure-app -o jsonpath='{.data.password}' | base64 -d 2>/dev/null)" "S3cretPw"

check "pod settings-pod Running" "$(jp pod settings-pod -n secure-app -o jsonpath='{.status.phase}')" "Running"

# grade the LESSON: env must be referenced, not hardcoded
check "APP_MODE wired via configMapKeyRef to app-settings" \
  "$(jp pod settings-pod -n secure-app -o jsonpath='{.spec.containers[0].env[?(@.name=="APP_MODE")].valueFrom.configMapKeyRef.name}')" "app-settings"
check "envFrom pulls secret db-creds" \
  "$(jp pod settings-pod -n secure-app -o jsonpath='{.spec.containers[0].envFrom[*].secretRef.name}')" "db-creds"

# the env vars must actually land inside the container
check "env APP_MODE inside container"  "$(kubectl exec settings-pod -n secure-app -- sh -c 'echo -n $APP_MODE' 2>/dev/null)" "production"
check "env username inside container"  "$(kubectl exec settings-pod -n secure-app -- sh -c 'echo -n $username' 2>/dev/null)" "admin"
check "env password inside container"  "$(kubectl exec settings-pod -n secure-app -- sh -c 'echo -n $password' 2>/dev/null)" "S3cretPw"

# securityContext fields graded exactly, at the level they belong
check "pod runAsUser=1000"    "$(jp pod settings-pod -n secure-app -o jsonpath='{.spec.securityContext.runAsUser}')" "1000"
check "pod runAsNonRoot=true" "$(jp pod settings-pod -n secure-app -o jsonpath='{.spec.securityContext.runAsNonRoot}')" "true"
check "container allowPrivilegeEscalation=false" \
  "$(jp pod settings-pod -n secure-app -o jsonpath='{.spec.containers[0].securityContext.allowPrivilegeEscalation}')" "false"
check "id -u inside container is 1000" "$(kubectl exec settings-pod -n secure-app -- id -u 2>/dev/null)" "1000"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 01..."

kubectl delete pod settings-pod -n secure-app --ignore-not-found --force --grace-period=0 2>/dev/null || true
kubectl delete configmap app-settings -n secure-app --ignore-not-found 2>/dev/null || true
kubectl delete secret db-creds -n secure-app --ignore-not-found 2>/dev/null || true
# the secure-app namespace is shared with scenarios 02 and 04; drop it only when empty
if [ -z "$(kubectl get pods,deploy -n secure-app -o name 2>/dev/null)" ]; then
  kubectl delete namespace secure-app --ignore-not-found 2>/dev/null || true
fi

echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
