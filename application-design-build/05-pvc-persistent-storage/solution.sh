#!/usr/bin/env bash
# Scenario 05 solution.
# Exam path:
#   kubectl get sc                          # a default class exists, so a
#                                           # bare PVC gets provisioned
#   write PVC + pod YAML (docs search term: "Persistent Volumes",
#   section "Claims As Volumes" has the pod-side snippet)
#   kubectl describe pvc data-claim -n design
#     -> "waiting for first consumer": WaitForFirstConsumer binding,
#        NOT an error; the claim binds when the pod schedules
#   delete + recreate the pod, then count lines in /data/log.txt
# The trap: panicking at the Pending PVC and adding a storageClassName
# or a hand-made PV. With WaitForFirstConsumer, Pending is the normal
# state until a pod consumes the claim.
set -euo pipefail

MANIFEST=$(mktemp)
cat > "$MANIFEST" <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data-claim
  namespace: design
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests:
      storage: 100Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: data-writer
  namespace: design
spec:
  containers:
  - name: writer
    image: busybox:1.36
    command: ["sh", "-c", "echo \"started $(date)\" >> /data/log.txt; sleep 3600"]
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: data-claim
EOF

kubectl apply -f "$MANIFEST"

echo "waiting for first start (PVC binds once the pod schedules)..."
kubectl wait --for=condition=Ready pod/data-writer -n design --timeout=120s

# the proof: delete the pod, recreate from the SAME manifest; the
# second start appends a second line to the same file
kubectl delete pod data-writer -n design
kubectl apply -f "$MANIFEST"
kubectl wait --for=condition=Ready pod/data-writer -n design --timeout=120s

kubectl exec data-writer -n design -- cat /data/log.txt
rm -f "$MANIFEST"
echo "done; run: bash lab.sh verify"
