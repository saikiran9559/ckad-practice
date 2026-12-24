#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# services-networking/03-ingress-host-routing - combined lab runner
# Usage: bash lab.sh setup    (install controller if needed, plant the apps)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (remove scenario objects; controller stays)

INGRESS_MANIFEST="https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.12.0/deploy/static/provider/baremetal/deploy.yaml"
MARKER=/tmp/.03-ingress-host-routing-nodeport

do_setup() {
# Scenario 03 setup: ingress-nginx controller (installed on demand) plus
# two app stacks (v1/v2), each deployment serving a distinct page from a
# mounted ConfigMap so host-routing results are distinguishable.
set -euo pipefail

echo "🔧 Setting up scenario 03: ingress host routing..."

# controller: install only if the nginx ingressclass is absent
if ! kubectl get ingressclass nginx >/dev/null 2>&1; then
  echo "   installing ingress-nginx controller (baremetal manifest)..."
  kubectl apply -f "$INGRESS_MANIFEST"
else
  echo "   ingressclass nginx already present; skipping controller install"
fi

kubectl rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=180s

# the admission webhook must have endpoints before any Ingress is
# created, or the apiserver rejects the create call outright
echo "   waiting for the admission webhook to be reachable..."
WEBHOOK_OK=0
for i in $(seq 1 60); do
  EP=$(kubectl get endpoints ingress-nginx-controller-admission -n ingress-nginx \
        -o jsonpath='{.subsets[0].addresses[0].ip}' 2>/dev/null || true)
  if [ -n "$EP" ]; then WEBHOOK_OK=1; break; fi
  sleep 3
done
if [ "$WEBHOOK_OK" != "1" ]; then
  echo "❌ ERROR: ingress-nginx admission webhook never got endpoints after 180s."
  echo "   Check 'kubectl get pods -n ingress-nginx' and rerun setup."
  exit 1
fi

# record the controller's HTTP NodePort for verify and for the student
NODEPORT=$(kubectl get svc ingress-nginx-controller -n ingress-nginx \
  -o jsonpath='{.spec.ports[?(@.name=="http")].nodePort}')
if [ -z "$NODEPORT" ]; then
  echo "❌ ERROR: could not read the controller's HTTP NodePort. Rerun setup."
  exit 1
fi
echo "$NODEPORT" > "$MARKER"

kubectl create namespace ingress-demo --dry-run=client -o yaml | kubectl apply -f -

# clean reruns
kubectl delete ingress web-ingress -n ingress-demo --ignore-not-found 2>/dev/null || true
kubectl delete deployment web-v1 web-v2 -n ingress-demo --ignore-not-found 2>/dev/null || true
kubectl delete svc web-v1-svc web-v2-svc -n ingress-demo --ignore-not-found 2>/dev/null || true
kubectl delete configmap html-v1 html-v2 -n ingress-demo --ignore-not-found 2>/dev/null || true

for V in v1 v2; do
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: html-$V
  namespace: ingress-demo
data:
  index.html: |
    app-$V
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web-$V
  namespace: ingress-demo
spec:
  replicas: 1
  selector:
    matchLabels:
      app: web-$V
  template:
    metadata:
      labels:
        app: web-$V
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        ports:
        - containerPort: 80
        volumeMounts:
        - name: html
          mountPath: /usr/share/nginx/html
      volumes:
      - name: html
        configMap:
          name: html-$V
---
apiVersion: v1
kind: Service
metadata:
  name: web-$V-svc
  namespace: ingress-demo
spec:
  type: ClusterIP
  selector:
    app: web-$V
  ports:
  - port: 80
    targetPort: 80
EOF
done

kubectl rollout status deployment/web-v1 -n ingress-demo --timeout=120s
kubectl rollout status deployment/web-v2 -n ingress-demo --timeout=120s

# prove both services answer before calling it ready
for V in v1 v2; do
  EP=$(kubectl get endpoints web-$V-svc -n ingress-demo \
        -o jsonpath='{.subsets[0].addresses[0].ip}' 2>/dev/null || true)
  if [ -z "$EP" ]; then
    echo "❌ ERROR: web-$V-svc has no endpoints; the apps are not ready. Rerun setup."
    exit 1
  fi
done

echo ""
echo "📋 Current state:"
kubectl get deploy,svc,endpoints -n ingress-demo
echo "   controller HTTP NodePort: $NODEPORT (test with curl -H 'Host: ...' http://127.0.0.1:$NODEPORT/)"
echo ""
echo "✅ Environment ready (controller up, both apps answering). Start your timer!"
}

do_verify() {
# Scenario 03 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 03 ==="

check "web-ingress uses ingressClassName nginx" \
  "$(jp ingress web-ingress -n ingress-demo -o jsonpath='{.spec.ingressClassName}')" "nginx"

check "rule 1 host is v1.shop.local" \
  "$(jp ingress web-ingress -n ingress-demo -o jsonpath='{.spec.rules[0].host}')" "v1.shop.local"
check "rule 1 pathType is Prefix" \
  "$(jp ingress web-ingress -n ingress-demo -o jsonpath='{.spec.rules[0].http.paths[0].pathType}')" "Prefix"
check "rule 1 path is /" \
  "$(jp ingress web-ingress -n ingress-demo -o jsonpath='{.spec.rules[0].http.paths[0].path}')" "/"
check "rule 1 backend is web-v1-svc" \
  "$(jp ingress web-ingress -n ingress-demo -o jsonpath='{.spec.rules[0].http.paths[0].backend.service.name}')" "web-v1-svc"
check "rule 1 backend port is 80" \
  "$(jp ingress web-ingress -n ingress-demo -o jsonpath='{.spec.rules[0].http.paths[0].backend.service.port.number}')" "80"

check "rule 2 host is v2.shop.local" \
  "$(jp ingress web-ingress -n ingress-demo -o jsonpath='{.spec.rules[1].host}')" "v2.shop.local"
check "rule 2 pathType is Prefix" \
  "$(jp ingress web-ingress -n ingress-demo -o jsonpath='{.spec.rules[1].http.paths[0].pathType}')" "Prefix"
check "rule 2 path is /" \
  "$(jp ingress web-ingress -n ingress-demo -o jsonpath='{.spec.rules[1].http.paths[0].path}')" "/"
check "rule 2 backend is web-v2-svc" \
  "$(jp ingress web-ingress -n ingress-demo -o jsonpath='{.spec.rules[1].http.paths[0].backend.service.name}')" "web-v2-svc"
check "rule 2 backend port is 80" \
  "$(jp ingress web-ingress -n ingress-demo -o jsonpath='{.spec.rules[1].http.paths[0].backend.service.port.number}')" "80"

NODEPORT=$(cat "$MARKER" 2>/dev/null)
if [ -z "$NODEPORT" ]; then
  bad "NodePort marker missing; rerun 'bash lab.sh setup' before solving"
else
  # the controller needs a few seconds to load a new Ingress config
  V1_OK=0; V2_OK=0
  for i in $(seq 1 10); do
    curl -s --max-time 3 -H "Host: v1.shop.local" "http://127.0.0.1:$NODEPORT/" 2>/dev/null | grep -q "app-v1" && V1_OK=1
    curl -s --max-time 3 -H "Host: v2.shop.local" "http://127.0.0.1:$NODEPORT/" 2>/dev/null | grep -q "app-v2" && V2_OK=1
    [ "$V1_OK" = "1" ] && [ "$V2_OK" = "1" ] && break
    sleep 3
  done
  [ "$V1_OK" = "1" ] && ok "Host v1.shop.local reaches app-v1 through the controller" \
                     || bad "Host v1.shop.local does not return app-v1 via NodePort $NODEPORT"
  [ "$V2_OK" = "1" ] && ok "Host v2.shop.local reaches app-v2 through the controller" \
                     || bad "Host v2.shop.local does not return app-v2 via NodePort $NODEPORT"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 03 cleanup: removes the scenario's objects. The ingress-nginx
# controller is left installed on purpose (other drills can reuse it).
set -u

echo "🧹 Cleaning up scenario 03..."

kubectl delete ingress web-ingress -n ingress-demo --ignore-not-found 2>/dev/null || true
kubectl delete namespace ingress-demo --ignore-not-found 2>/dev/null || true
rm -f "$MARKER" || true

echo "✅ Scenario 03 cleaned up (ingress-nginx controller left installed)."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
