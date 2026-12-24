#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# environment-config-security/04-crd-custom-resource - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset)

do_setup() {
# Scenario 04 setup: installs the docs example CRD (crontabs); the
# student discovers it, reads its schema and creates a CR to spec.
set -euo pipefail

echo "🔧 Setting up scenario 04: CRD discovery and custom resource..."

kubectl create namespace secure-app --dry-run=client -o yaml | kubectl apply -f -

# clean reruns: drop a previous attempt's CR and answer file
# (the CR type may not exist yet on the first run, hence the || true)
kubectl delete crontab backup-job -n secure-app --ignore-not-found 2>/dev/null || true
rm -f /root/crd-name.txt

kubectl apply -f - <<'EOF'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: crontabs.stable.example.com
spec:
  group: stable.example.com
  versions:
  - name: v1
    served: true
    storage: true
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            properties:
              cronSpec:
                type: string
              image:
                type: string
              replicas:
                type: integer
  scope: Namespaced
  names:
    plural: crontabs
    singular: crontab
    kind: CronTab
    shortNames:
    - ct
EOF

# the CRD exists for certain here, so kubectl wait cannot hit a
# missing resource; Established = API endpoint is being served
kubectl wait --for=condition=Established crd/crontabs.stable.example.com --timeout=60s

# prove the resource type is discoverable before declaring ready
if ! kubectl get crontabs -n secure-app >/dev/null 2>&1; then
  echo "❌ ERROR: 'kubectl get crontabs' fails; the CRD endpoint never came up. Rerun setup."
  exit 1
fi
if kubectl get crontab backup-job -n secure-app >/dev/null 2>&1; then
  echo "❌ ERROR: backup-job still present after cleanup; rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get crd | grep -v NAME | awk '{print "  CRD: " $1}' | grep example.com || true
echo ""
echo "✅ Environment ready (CRD Established). Start your timer!"
}

do_verify() {
# Scenario 04 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 04 ==="

# part (a): the full CRD name was discovered and saved (whitespace-trimmed)
NAME=$(tr -d '[:space:]' < /root/crd-name.txt 2>/dev/null)
check "/root/crd-name.txt holds the full CRD name" "${NAME:-}" "crontabs.stable.example.com"

# part (c): the CR and its dictated spec fields
check "CronTab backup-job exists in secure-app" \
  "$(jp crontab backup-job -n secure-app -o jsonpath='{.metadata.name}')" "backup-job"
check "spec.cronSpec is */5 * * * *" \
  "$(jp crontab backup-job -n secure-app -o jsonpath='{.spec.cronSpec}')" "*/5 * * * *"
check "spec.image is busybox:1.36" \
  "$(jp crontab backup-job -n secure-app -o jsonpath='{.spec.image}')" "busybox:1.36"
check "spec.replicas is 2" \
  "$(jp crontab backup-job -n secure-app -o jsonpath='{.spec.replicas}')" "2"

# the shortname route must resolve too (proves api-resources discovery)
if kubectl get ct backup-job -n secure-app >/dev/null 2>&1; then
  ok "resource reachable via shortname 'kubectl get ct'"
else
  bad "shortname lookup failed: 'kubectl get ct backup-job -n secure-app'"
fi

# constraint: CRD itself untouched
check "CRD still Namespaced with kind CronTab" \
  "$(jp crd crontabs.stable.example.com -o jsonpath='{.spec.scope}/{.spec.names.kind}')" "Namespaced/CronTab"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 04 cleanup: removes its own objects; secure-app is shared
# with scenarios 01/02, so the namespace goes only when they are gone.
set -u

echo "🧹 Cleaning up scenario 04..."

kubectl delete crontab backup-job -n secure-app --ignore-not-found 2>/dev/null || true
kubectl delete crd crontabs.stable.example.com --ignore-not-found 2>/dev/null || true
rm -f /root/crd-name.txt

# delete the shared namespace only if the other scenarios' objects are gone
if ! kubectl get pod settings-pod -n secure-app >/dev/null 2>&1 && \
   ! kubectl get deployment inventory-api -n secure-app >/dev/null 2>&1; then
  kubectl delete namespace secure-app --ignore-not-found 2>/dev/null || true
else
  echo "  (namespace secure-app kept: scenario 01/02 objects still present)"
fi

echo "✅ Scenario 04 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
