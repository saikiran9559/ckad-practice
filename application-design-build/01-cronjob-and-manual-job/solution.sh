#!/usr/bin/env bash
# Scenario 01 solution.
# Exam path:
#   kubectl create cronjob -h                      # imperative form covers
#                                                  # schedule, image, command
#   kubectl create cronjob log-rotator ... --dry-run=client -o yaml > cj.yaml
#   edit cj.yaml: add concurrencyPolicy, successfulJobsHistoryLimit,
#   backoffLimit (these three have NO imperative flags), keep the
#   generated restartPolicy: OnFailure (create cronjob's default).
#   Docs search term: "CronJob".
# Here the finished YAML is applied directly so the script runs end to end.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: batch/v1
kind: CronJob
metadata:
  name: log-rotator
  namespace: design
spec:
  schedule: "*/2 * * * *"
  concurrencyPolicy: Forbid           # no imperative flag; must land in YAML
  successfulJobsHistoryLimit: 3
  jobTemplate:
    spec:
      backoffLimit: 2                 # lives on the Job spec, NOT the pod
      template:
        spec:
          restartPolicy: OnFailure    # pods of a Job can never be Always
          containers:
          - name: log-rotator
            image: busybox:1.36
            command: ["sh", "-c", "echo rotating logs at $(date)"]
EOF

# the manual run: --from copies the CronJob's pod template into a one-off
# Job and sets no ownerReferences (the cronjob controller would)
kubectl create job log-rotator-manual --from=cronjob/log-rotator -n design

echo "waiting for the manual job to complete..."
kubectl wait --for=condition=complete job/log-rotator-manual -n design --timeout=120s

kubectl get cronjob,job -n design
echo "done; run: bash lab.sh verify"
