#!/usr/bin/env bash
# Scenario 02 solution.
# Diagnosis path you would walk in the exam:
#   kubectl get pods -n observe                       # payment-xxx CrashLoopBackOff, restarts climbing
#   kubectl logs deploy/payment -n observe            # "FATAL: DB_HOST not set"  <- the whole story
#     (if logs come back empty mid-restart, add --previous: the last
#      crashed attempt keeps its log; stderr and stdout share one stream)
#   kubectl get deploy payment -n observe -o yaml     # container has NO env: block
# So: capture the line to the answer file, then set the env var on the
# deployment. set env edits only the pod template's env, never the
# command, and the template change rolls out a brand new pod (0 restarts).
set -euo pipefail

# part a: save the exact error line, nothing else, to the answer file
POD=$(kubectl get pods -n observe -l app=payment -o jsonpath='{.items[0].metadata.name}')
( kubectl logs "$POD" -n observe 2>/dev/null || kubectl logs "$POD" -n observe --previous ) \
  | grep -F 'FATAL: DB_HOST not set' | head -1 > /root/payment-error.txt
cat /root/payment-error.txt

# part b: fix the env IN PLACE on the deployment; do not touch the command
kubectl set env deployment/payment DB_HOST=mysql.observe.svc.cluster.local -n observe

# the template change replaces the crashing pod with a fresh one
kubectl rollout status deployment/payment -n observe --timeout=120s

kubectl get deployment,pod -n observe
echo "done; run: bash lab.sh verify"
