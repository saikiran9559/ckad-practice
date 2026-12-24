#!/usr/bin/env bash
command -v kubectl >/dev/null 2>&1 || { echo "❌ kubectl not found: run this on a Kubernetes playground (KillerCoda kubeadm), not plain Ubuntu."; exit 1; }
# application-design-build/01-cronjob-and-manual-job - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (full reset, restores anything setup broke)

do_setup() {
# Scenario 01 setup: a clean namespace. This is a BUILD scenario, so
# setup only guarantees the objects the student must create do not
# already exist (rerun = reset).
set -euo pipefail

echo "🔧 Setting up scenario 01: CronJob and manual Job..."

kubectl create namespace design --dry-run=client -o yaml | kubectl apply -f -

# clean reruns: deleting the CronJob cascades to the Jobs it spawned
kubectl delete cronjob log-rotator -n design --ignore-not-found 2>/dev/null || true
kubectl delete job log-rotator-manual -n design --ignore-not-found 2>/dev/null || true

# prove the slate is clean before declaring ready
if kubectl get cronjob log-rotator -n design >/dev/null 2>&1; then
  echo "❌ ERROR: cronjob log-rotator still exists in design; rerun setup."
  exit 1
fi
if kubectl get job log-rotator-manual -n design >/dev/null 2>&1; then
  echo "❌ ERROR: job log-rotator-manual still exists in design; rerun setup."
  exit 1
fi

echo ""
echo "📋 Current state:"
kubectl get cronjob,job -n design 2>/dev/null || true
echo ""
echo "✅ Environment ready (namespace design is clean). Start your timer!"
}

do_verify() {
# Scenario 01 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }
check(){ [ "$2" = "$3" ] && ok "$1" || bad "$1 (got: '${2:-<none>}', want: '$3')"; }
jp(){ kubectl get "$@" 2>/dev/null; }

echo "=== Verifying scenario 01 ==="

check "CronJob schedule is */2 * * * *"    "$(jp cronjob log-rotator -n design -o jsonpath='{.spec.schedule}')" "*/2 * * * *"
check "concurrencyPolicy is Forbid"        "$(jp cronjob log-rotator -n design -o jsonpath='{.spec.concurrencyPolicy}')" "Forbid"
check "successfulJobsHistoryLimit is 3"    "$(jp cronjob log-rotator -n design -o jsonpath='{.spec.successfulJobsHistoryLimit}')" "3"
check "jobTemplate backoffLimit is 2"      "$(jp cronjob log-rotator -n design -o jsonpath='{.spec.jobTemplate.spec.backoffLimit}')" "2"
check "restartPolicy is OnFailure"         "$(jp cronjob log-rotator -n design -o jsonpath='{.spec.jobTemplate.spec.template.spec.restartPolicy}')" "OnFailure"
check "CronJob image is busybox:1.36"      "$(jp cronjob log-rotator -n design -o jsonpath='{.spec.jobTemplate.spec.template.spec.containers[0].image}')" "busybox:1.36"

if kubectl get job log-rotator-manual -n design >/dev/null 2>&1; then
  ok "Job log-rotator-manual exists"
  # a manually triggered Job carries no ownerReferences; jobs spawned by
  # the cronjob controller are owned by the CronJob
  check "Job created manually (no ownerReferences)" "$(jp job log-rotator-manual -n design -o jsonpath='{.metadata.ownerReferences}')" ""
  check "Job image matches the CronJob"             "$(jp job log-rotator-manual -n design -o jsonpath='{.spec.template.spec.containers[0].image}')" "busybox:1.36"
  check "Job has succeeded"                         "$(jp job log-rotator-manual -n design -o jsonpath='{.status.succeeded}')" "1"
else
  bad "Job log-rotator-manual exists (got: '<missing>', want: 'present')"
  bad "Job created manually (job missing)"
  bad "Job image matches the CronJob (job missing)"
  bad "Job has succeeded (job missing)"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 01 cleanup: removes everything the scenario created.
set -u

echo "🧹 Cleaning up scenario 01..."

kubectl delete cronjob log-rotator -n design --ignore-not-found 2>/dev/null || true
kubectl delete job log-rotator-manual -n design --ignore-not-found 2>/dev/null || true
# the design namespace is shared with scenarios 02-06; drop it only when empty
if [ -z "$(kubectl get cronjob,job,pods,deploy,ds,pvc -n design -o name 2>/dev/null)" ]; then
  kubectl delete namespace design --ignore-not-found 2>/dev/null || true
fi

echo "✅ Scenario 01 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
