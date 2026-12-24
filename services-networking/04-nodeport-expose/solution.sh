#!/usr/bin/env bash
# Scenario 04 solution.
# Exam path:
#   kubectl expose deployment portal --name=portal-svc --type=NodePort \
#     --port=80 --target-port=80 -n netfix
#   -> correct selector/ports in one line, BUT kubectl expose cannot pin
#      the nodePort; the apiserver picks a random one from 30000-32767.
#   Then pin it: kubectl patch (or kubectl edit) spec.ports[0].nodePort.
# Writing the full Service YAML with nodePort: 30080 from the start is
# equally valid; this file shows the two-step route most people take.
set -euo pipefail

kubectl expose deployment portal --name=portal-svc --type=NodePort \
  --port=80 --target-port=80 -n netfix

# pin the node port to the dictated value (valid range 30000-32767)
kubectl patch svc portal-svc -n netfix --type merge -p '
spec:
  ports:
  - port: 80
    targetPort: 80
    nodePort: 30080
'

echo "waiting for endpoints..."
for i in $(seq 1 20); do
  N=$(kubectl get endpoints portal-svc -n netfix -o jsonpath='{.subsets[0].addresses[*].ip}' 2>/dev/null | wc -w | tr -d ' ')
  [ "$N" = "2" ] && break
  sleep 1
done

kubectl get svc,endpoints portal-svc -n netfix 2>/dev/null || kubectl get svc,endpoints -n netfix
curl -s --max-time 3 http://127.0.0.1:30080 | head -4
echo "done; run: bash lab.sh verify"
