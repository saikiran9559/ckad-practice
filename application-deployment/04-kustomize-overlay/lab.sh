#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# application-deployment/04-kustomize-overlay - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, removes everything setup created)

BASE=/root/kustom/base
OVERLAY=/root/kustom/overlays/prod
MARKER=/tmp/.04-kustomize-overlay-base-sum

base_sum() {
  # one checksum over the base dir's contents, order-stable
  find "$BASE" -type f -print0 2>/dev/null | sort -z | xargs -0 cat 2>/dev/null | md5sum | cut -d' ' -f1
}

do_setup() {
# Scenario 04 setup: plants the base manifests only. The student
# authors the prod overlay; nothing here is broken.
set -euo pipefail

echo "🔧 Setting up scenario 04: kustomize overlay..."

kubectl create namespace deploy --dry-run=client -o yaml | kubectl apply -f -

# clean reruns: previous overlay dir and any prod- objects
rm -rf /root/kustom/overlays
kubectl delete deployment prod-web -n deploy --ignore-not-found
kubectl delete service prod-web-svc -n deploy --ignore-not-found
rm -f "$MARKER"

mkdir -p "$BASE"

cat > "$BASE/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  labels:
    app: web
spec:
  replicas: 1
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
EOF

cat > "$BASE/service.yaml" <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: web-svc
spec:
  type: ClusterIP
  selector:
    app: web
  ports:
  - port: 80
    targetPort: 80
EOF

cat > "$BASE/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - deployment.yaml
  - service.yaml
EOF

# record the base checksum so verify can prove the base was not edited
base_sum > "$MARKER"

# prove the base renders before calling it ready
if ! kubectl kustomize "$BASE" >/dev/null 2>&1; then
  echo "❌ ERROR: base kustomization does not render; rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
find /root/kustom -type f | sort
echo ""
echo "✅ Environment ready (base manifests in /root/kustom/base). Start your timer!"
}

do_verify() {
# Scenario 04 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 04 ==="

check "deployment prod-web exists in ns deploy" "$(jp deploy prod-web -n deploy -o jsonpath='{.metadata.name}')" "prod-web"
check "prod-web image is nginx:1.29"            "$(jp deploy prod-web -n deploy -o jsonpath='{.spec.template.spec.containers[0].image}')" "nginx:1.29"
check "prod-web has 3 ready replicas"           "$(jp deploy prod-web -n deploy -o jsonpath='{.status.readyReplicas}')" "3"
check "service prod-web-svc exists in ns deploy" "$(jp svc prod-web-svc -n deploy -o jsonpath='{.metadata.name}')" "prod-web-svc"

if [ -f "$OVERLAY/kustomization.yaml" ]; then
  ok "overlay kustomization.yaml exists"
  if grep -q 'namePrefix' "$OVERLAY/kustomization.yaml"; then
    ok "overlay uses namePrefix"
  else
    bad "overlay uses namePrefix (got: no namePrefix in $OVERLAY/kustomization.yaml)"
  fi
else
  bad "overlay kustomization.yaml exists (got: missing $OVERLAY/kustomization.yaml)"
  bad "overlay uses namePrefix (overlay file missing)"
fi

# the base must be byte-identical to what setup planted
if [ -f "$MARKER" ]; then
  check "base dir untouched (checksum match)" "$(base_sum)" "$(cat "$MARKER")"
else
  bad "base dir untouched (marker $MARKER missing; rerun setup before grading)"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 04 cleanup: removes objects, the kustom tree, and the marker.
set -u

echo "🧹 Cleaning up scenario 04..."

kubectl delete deployment prod-web -n deploy --ignore-not-found 2>/dev/null || true
kubectl delete service prod-web-svc -n deploy --ignore-not-found 2>/dev/null || true
rm -rf /root/kustom
rm -f "$MARKER"

# the deploy namespace is shared with the other scenarios; drop it only when empty
if [ -z "$(kubectl get deploy,svc -n deploy -o name 2>/dev/null)" ]; then
  kubectl delete namespace deploy --ignore-not-found 2>/dev/null || true
fi

echo "✅ Scenario 04 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
