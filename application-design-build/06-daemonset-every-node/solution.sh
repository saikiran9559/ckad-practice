#!/usr/bin/env bash
# Scenario 06 solution.
# Exam path:
#   kubectl create daemonset            # does not exist; so:
#   kubectl create deployment node-monitor --image=busybox:1.36 \
#     --dry-run=client -o yaml > ds.yaml
#   edit ds.yaml: kind: DaemonSet, DELETE replicas and strategy
#   (a DaemonSet has neither field; leaving them in = apply error)
#   kubectl describe node | grep -i taint
#     -> node-role.kubernetes.io/control-plane:NoSchedule
#   add the matching toleration to the POD TEMPLATE (not ds.spec)
# Docs search term: "DaemonSet" (the page's manifest already shows a
# control-plane toleration block to copy).
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: node-monitor
  namespace: design
spec:
  selector:
    matchLabels:
      app: node-monitor
  template:
    metadata:
      labels:
        app: node-monitor
    spec:
      tolerations:
      - key: node-role.kubernetes.io/control-plane   # taint key verbatim
        operator: Exists                             # no value needed
        effect: NoSchedule
      containers:
      - name: node-monitor
        image: busybox:1.36
        command: ["sh", "-c", "while true; do date; sleep 30; done"]
EOF

echo "waiting for a pod on every node..."
kubectl rollout status ds/node-monitor -n design --timeout=120s

kubectl get ds node-monitor -n design
kubectl get pods -n design -o wide | grep node-monitor
echo "done; run: bash lab.sh verify"
