#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# environment-config-security/02-rbac-forbidden-fix - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset)

do_setup() {
# Scenario 02 setup: deployment polls the API with its SA token, but no
# Role/RoleBinding exists, so every poll gets 403 (the planted fault).
set -euo pipefail

echo "🔧 Setting up scenario 02: RBAC 403..."

kubectl create namespace secure-app --dry-run=client -o yaml | kubectl apply -f -

# clean reruns: remove the fix AND the app, then rebuild the app
kubectl delete rolebinding inventory-sa-binding -n secure-app --ignore-not-found 2>/dev/null || true
kubectl delete role configmap-reader -n secure-app --ignore-not-found 2>/dev/null || true
kubectl delete deployment inventory-api -n secure-app --ignore-not-found 2>/dev/null || true
kubectl delete configmap inventory-data -n secure-app --ignore-not-found 2>/dev/null || true
kubectl delete serviceaccount inventory-sa -n secure-app --ignore-not-found 2>/dev/null || true
rm -f /tmp/.ckad-ecs02-deploy-uid

kubectl create serviceaccount inventory-sa -n secure-app
kubectl create configmap inventory-data -n secure-app --from-literal=items=42

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: inventory-api
  namespace: secure-app
  labels:
    app: inventory-api
spec:
  replicas: 1
  selector:
    matchLabels:
      app: inventory-api
  template:
    metadata:
      labels:
        app: inventory-api
    spec:
      serviceAccountName: inventory-sa
      containers:
      - name: api
        image: curlimages/curl:8.11.0
        command: ["sh", "-c"]
        args:
        - |
          while true; do
            CODE=$(curl -s -o /dev/null -w "%{http_code}" \
              --cacert /var/run/secrets/kubernetes.io/serviceaccount/ca.crt \
              -H "Authorization: Bearer $(cat /var/run/secrets/kubernetes.io/serviceaccount/token)" \
              https://kubernetes.default.svc.cluster.local/api/v1/namespaces/secure-app/configmaps)
            echo "configmap list returned HTTP $CODE"
            sleep 10
          done
EOF

kubectl rollout status deployment/inventory-api -n secure-app --timeout=120s

# marker: verify compares this UID so a delete+recreate of the deployment fails
kubectl get deployment inventory-api -n secure-app -o jsonpath='{.metadata.uid}' > /tmp/.ckad-ecs02-deploy-uid

# prove the fault landed: the first poll iterations must log 403
FOUND=""
for i in $(seq 1 12); do
  if kubectl logs deployment/inventory-api -n secure-app --tail=5 2>/dev/null | grep -q "HTTP 403"; then
    FOUND=yes
    break
  fi
  sleep 5
done
if [ -z "$FOUND" ]; then
  echo "❌ ERROR: app logs never showed HTTP 403; the fault did not land."
  echo "   Check 'kubectl logs deployment/inventory-api -n secure-app' and rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get deploy,pod,sa -n secure-app
echo ""
echo "📜 App logs:"
kubectl logs deployment/inventory-api -n secure-app --tail=3
echo ""
echo "✅ Environment ready (403 confirmed in the app logs). Start your timer!"
}

do_verify() {
# Scenario 02 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 02 ==="

# role: exactly configmaps, exactly get+list (order-independent compare)
check "Role configmap-reader exists" "$(jp role configmap-reader -n secure-app -o jsonpath='{.metadata.name}')" "configmap-reader"
check "Role has a single rule" "$(jp role configmap-reader -n secure-app -o jsonpath='{.rules}' | grep -o 'apiGroups' | wc -l | tr -d ' ')" "1"
check "Role resource is configmaps only" "$(jp role configmap-reader -n secure-app -o jsonpath='{.rules[0].resources[*]}')" "configmaps"
VERBS=$(jp role configmap-reader -n secure-app -o jsonpath='{.rules[0].verbs[*]}' | tr ' ' '\n' | sort | tr '\n' ' ' | sed 's/ $//')
check "Role verbs exactly get list" "$VERBS" "get list"

# rolebinding wiring
check "RoleBinding references Role configmap-reader" "$(jp rolebinding inventory-sa-binding -n secure-app -o jsonpath='{.roleRef.kind}/{.roleRef.name}')" "Role/configmap-reader"
check "RoleBinding subject is SA inventory-sa" "$(jp rolebinding inventory-sa-binding -n secure-app -o jsonpath='{.subjects[0].kind}/{.subjects[0].name}')" "ServiceAccount/inventory-sa"
SUBJ_NS=$(jp rolebinding inventory-sa-binding -n secure-app -o jsonpath='{.subjects[0].namespace}')
check "RoleBinding subject namespace" "${SUBJ_NS:-secure-app}" "secure-app"

# the SA itself must now be authorized
check "SA can list configmaps (auth can-i)" "$(kubectl auth can-i list configmaps -n secure-app --as=system:serviceaccount:secure-app:inventory-sa 2>/dev/null)" "yes"

# deployment untouched: same UID as setup recorded
if [ -f /tmp/.ckad-ecs02-deploy-uid ]; then
  check "Deployment untouched (same UID as setup)" "$(jp deployment inventory-api -n secure-app -o jsonpath='{.metadata.uid}')" "$(cat /tmp/.ckad-ecs02-deploy-uid)"
else
  bad "Deployment UID marker /tmp/.ckad-ecs02-deploy-uid missing (did setup run on this node?)"
fi

# the app itself must see 200; poll loop runs every 10s, allow ~30s
HTTP200=""
for i in $(seq 1 10); do
  LAST=$(kubectl logs deployment/inventory-api -n secure-app --tail=1 2>/dev/null)
  if echo "$LAST" | grep -q "configmap list returned HTTP 200"; then
    HTTP200=yes
    break
  fi
  sleep 3
done
if [ -n "$HTTP200" ]; then
  ok "latest app log line shows HTTP 200"
else
  bad "latest app log line shows HTTP 200 (got: '${LAST:-<no logs>}', want: 'configmap list returned HTTP 200')"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 02 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 02..."

kubectl delete rolebinding inventory-sa-binding -n secure-app --ignore-not-found 2>/dev/null || true
kubectl delete role configmap-reader -n secure-app --ignore-not-found 2>/dev/null || true
kubectl delete deployment inventory-api -n secure-app --ignore-not-found 2>/dev/null || true
kubectl delete configmap inventory-data -n secure-app --ignore-not-found 2>/dev/null || true
kubectl delete serviceaccount inventory-sa -n secure-app --ignore-not-found 2>/dev/null || true
# the secure-app namespace is shared with scenarios 01 and 04; drop it only when empty
if [ -z "$(kubectl get pods,deploy -n secure-app -o name 2>/dev/null)" ]; then
  kubectl delete namespace secure-app --ignore-not-found 2>/dev/null || true
fi
rm -f /tmp/.ckad-ecs02-deploy-uid

echo "✅ Scenario 02 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
