#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# observability-maintenance/03-api-deprecations - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, removes everything setup created)

do_setup() {
# Scenario 03 setup: writes a manifest that still speaks apps/v1beta1,
# batch/v1beta1 and policy/v1beta1, none of which are served anymore.
# The deployment also omits spec.selector (legal back then, required
# in apps/v1), which is the second trap.
set -euo pipefail

echo "🔧 Setting up scenario 03: legacy apiVersion manifest..."

kubectl create namespace observe --dry-run=client -o yaml | kubectl apply -f -

# clean reruns: drop objects a previous attempt may have created
kubectl delete deployment legacy-web -n observe --ignore-not-found 2>/dev/null || true
kubectl delete cronjob legacy-report -n observe --ignore-not-found 2>/dev/null || true
kubectl delete pdb legacy-pdb -n observe --ignore-not-found 2>/dev/null || true

# (re)write the legacy file; overwriting also resets a half-edited file
cat > /root/legacy-app.yaml <<'EOF'
apiVersion: apps/v1beta1
kind: Deployment
metadata:
  name: legacy-web
  namespace: observe
spec:
  replicas: 2
  template:
    metadata:
      labels:
        app: legacy-web
    spec:
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: batch/v1beta1
kind: CronJob
metadata:
  name: legacy-report
  namespace: observe
spec:
  schedule: "0 * * * *"
  jobTemplate:
    spec:
      template:
        spec:
          containers:
          - name: report
            image: busybox:1.36
            command: ["sh", "-c", "echo generating hourly report"]
          restartPolicy: OnFailure
---
apiVersion: policy/v1beta1
kind: PodDisruptionBudget
metadata:
  name: legacy-pdb
  namespace: observe
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: legacy-web
EOF

# pristine copy so a rerun or cleanup can tell what setup wrote
cp /root/legacy-app.yaml /tmp/.ckad-om-03-legacy-app.yaml.orig

# prove the fault: the apply MUST be rejected with "no matches for kind"
if OUT=$(kubectl apply -f /root/legacy-app.yaml 2>&1); then
  echo "❌ ERROR: the legacy manifest applied cleanly; this cluster still"
  echo "   serves the beta groups and the scenario has no fault. Output:"
  echo "$OUT"
  # roll back anything that slipped in
  kubectl delete -f /root/legacy-app.yaml --ignore-not-found 2>/dev/null || true
  exit 1
fi
if ! echo "$OUT" | grep -q "no matches for kind"; then
  echo "❌ ERROR: apply failed, but not with the expected 'no matches for kind':"
  echo "$OUT"
  exit 1
fi

echo ""
echo "📋 The teammate's attempt reproduces like this:"
echo "$OUT" | head -5
echo ""
echo "✅ Environment ready (legacy manifest confirmed rejected). Start your timer!"
}

do_verify() {
# Scenario 03 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 03 ==="

# the file itself is graded: served versions in, beta versions out
if [ -f /root/legacy-app.yaml ]; then
  ok "/root/legacy-app.yaml still exists"
else
  bad "/root/legacy-app.yaml missing (fix the file in place, do not delete it)"
fi
grep -q '^apiVersion: apps/v1$' /root/legacy-app.yaml 2>/dev/null \
  && ok "file uses apps/v1 for the Deployment" \
  || bad "file does not contain 'apiVersion: apps/v1'"
grep -q '^apiVersion: batch/v1$' /root/legacy-app.yaml 2>/dev/null \
  && ok "file uses batch/v1 for the CronJob" \
  || bad "file does not contain 'apiVersion: batch/v1'"
grep -q '^apiVersion: policy/v1$' /root/legacy-app.yaml 2>/dev/null \
  && ok "file uses policy/v1 for the PodDisruptionBudget" \
  || bad "file does not contain 'apiVersion: policy/v1'"
BETA=$(grep -c '^apiVersion: .*beta' /root/legacy-app.yaml 2>/dev/null || true)
check "no beta apiVersions left in the file" "${BETA:-0}" "0"

# live objects
check "deployment legacy-web has 2 ready replicas" "$(jp deployment legacy-web -n observe -o jsonpath='{.status.readyReplicas}')" "2"
check "deployment selector matchLabels app=legacy-web" "$(jp deployment legacy-web -n observe -o jsonpath='{.spec.selector.matchLabels.app}')" "legacy-web"
check "deployment image untouched" "$(jp deployment legacy-web -n observe -o jsonpath='{.spec.template.spec.containers[0].image}')" "nginx:1.27"
check "cronjob legacy-report schedule" "$(jp cronjob legacy-report -n observe -o jsonpath='{.spec.schedule}')" "0 * * * *"
check "pdb legacy-pdb minAvailable 1" "$(jp pdb legacy-pdb -n observe -o jsonpath='{.spec.minAvailable}')" "1"

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 03 cleanup: removes everything the scenario created. The
# observe namespace is shared with other scenarios in this domain, so
# it is deleted only when nothing else is left in it.
set -u

echo "🧹 Cleaning up scenario 03..."

kubectl delete deployment legacy-web -n observe --ignore-not-found 2>/dev/null || true
kubectl delete cronjob legacy-report -n observe --ignore-not-found 2>/dev/null || true
kubectl delete pdb legacy-pdb -n observe --ignore-not-found 2>/dev/null || true
rm -f /root/legacy-app.yaml /tmp/.ckad-om-03-legacy-app.yaml.orig

LEFT=$(kubectl get deploy,cronjob,pdb,pod -n observe --no-headers 2>/dev/null | wc -l | tr -d ' ')
if [ "${LEFT:-0}" = "0" ]; then
  kubectl delete namespace observe --ignore-not-found 2>/dev/null || true
  echo "   (namespace observe was empty, removed it too)"
else
  echo "   (namespace observe kept: other scenarios still have objects in it)"
fi

echo "✅ Scenario 03 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
