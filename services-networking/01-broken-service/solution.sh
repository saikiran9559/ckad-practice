#!/usr/bin/env bash
# Scenario 01 solution.
# Diagnosis path you would walk in the exam:
#   kubectl exec tester -n netfix -- wget -qO- --timeout=2 http://web-svc.netfix.svc.cluster.local
#                                                   # times out: service answers nobody
#   kubectl get endpoints web-svc -n netfix         # ENDPOINTS: <none>  <- the key signal
#   kubectl get pods -n netfix --show-labels        # pods carry app=web
#   kubectl get svc web-svc -n netfix -o yaml       # selector app=web-frontend, targetPort 8080
# Two mismatches: the selector matches no pods (so no endpoints at all),
# and even with the right selector, targetPort 8080 would hit a closed
# port (nginx listens on 80). Both fixed with one patch; kubectl edit
# works just as well in the exam.
set -euo pipefail

kubectl patch svc web-svc -n netfix --type merge -p '
spec:
  selector:
    app: web
  ports:
  - port: 80
    targetPort: 80
'

# endpoints populate within a second or two; no pod restart involved
echo "waiting for endpoints..."
for i in $(seq 1 20); do
  N=$(kubectl get endpoints web-svc -n netfix -o jsonpath='{.subsets[0].addresses[*].ip}' 2>/dev/null | wc -w | tr -d ' ')
  [ "$N" = "2" ] && break
  sleep 1
done

kubectl get svc,endpoints -n netfix
kubectl exec tester -n netfix -- wget -qO- --timeout=3 http://web-svc.netfix.svc.cluster.local | head -4
echo "done; run: bash lab.sh verify"
