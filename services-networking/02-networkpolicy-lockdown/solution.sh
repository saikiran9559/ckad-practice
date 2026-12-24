#!/usr/bin/env bash
# Scenario 02 solution.
# This is a BUILD task; the path in the exam:
#   docs search "Network Policies" -> kubernetes.io page carries both
#   pieces ready-made:
#     - "Default deny all ingress traffic": copy verbatim, set the
#       namespace and the dictated name.
#     - the big example policy at the top of the page: trim it down to
#       one from entry (podSelector role=backend) and one port (TCP 80).
# Traps worth knowing:
#   - an EMPTY podSelector ({}) selects every pod in the namespace;
#     omitting the field entirely is invalid.
#   - from.podSelector WITHOUT a namespaceSelector means "same
#     namespace". Adding `namespaceSelector: {}` would widen it to
#     role=backend pods in EVERY namespace; the verifier fails that.
#   - `ports:` sits at the same indent level as `from:` inside the
#     ingress rule, not nested under it.
#   - policies are additive: deny-all plus allow-one coexist; the
#     union of allows wins for the selected pods.
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: netpol
spec:
  podSelector: {}
  policyTypes:
  - Ingress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-backend-to-db
  namespace: netpol
spec:
  podSelector:
    matchLabels:
      role: db
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          role: backend
    ports:
    - protocol: TCP
      port: 80
EOF

# quick self-check, same probes the verifier uses
DBIP=$(kubectl get pod db -n netpol -o jsonpath='{.status.podIP}')
echo "backend -> db (should answer):"
kubectl exec backend -n netpol -- wget -qO- --timeout=3 "http://$DBIP" | head -4
echo "frontend -> db (should time out):"
kubectl exec frontend -n netpol -- wget -qO- --timeout=3 "http://$DBIP" >/dev/null 2>&1 \
  && echo "UNEXPECTED: frontend got through" || echo "blocked, as intended"

kubectl get networkpolicy -n netpol
echo "done; run: bash lab.sh verify"
