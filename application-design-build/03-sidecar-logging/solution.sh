#!/usr/bin/env bash
# Scenario 03 solution.
# Exam path:
#   Docs search term: "Sidecar Containers". The page's first example is
#   exactly this shape: a pod whose initContainers entry carries
#   restartPolicy: Always. Copy it, rename, adjust commands.
# The trap: putting log-agent under containers ALSO works at runtime,
# but it is not a sidecar (no guaranteed start order, blocks Job
# completion) and the verifier rejects it. The other trap: an init
# container running tail -F WITHOUT restartPolicy: Always never
# finishes, so the pod sticks in Init:0/1 forever.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: app-with-sidecar
  namespace: design
spec:
  initContainers:
  - name: log-agent
    image: busybox:1.36
    restartPolicy: Always             # THE sidecar field; without it the
                                      # pod never leaves the Init phase
    command: ["sh", "-c", "tail -F /var/log/app/app.log"]
    volumeMounts:
    - name: logs
      mountPath: /var/log/app
  containers:
  - name: app
    image: busybox:1.36
    command: ["sh", "-c", "while true; do echo $(date) request handled >> /var/log/app/app.log; sleep 2; done"]
    volumeMounts:
    - name: logs
      mountPath: /var/log/app
  volumes:
  - name: logs
    emptyDir: {}
EOF

echo "waiting for the pod to come up..."
kubectl wait --for=condition=Ready pod/app-with-sidecar -n design --timeout=120s

# the proof the pattern works: file log visible through kubectl logs
sleep 4
kubectl logs app-with-sidecar -c log-agent -n design | tail -3
echo "done; run: bash lab.sh verify"
