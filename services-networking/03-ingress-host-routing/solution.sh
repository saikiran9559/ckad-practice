#!/usr/bin/env bash
# Scenario 03 solution.
# Path you would walk in the exam:
#   kubectl get ingressclass                         # -> nginx: the value for ingressClassName
#   docs search "Ingress" -> "Name based virtual hosting" example: two
#   hosts, one backend each; copy it and swap in the names below.
# Traps:
#   - forgetting ingressClassName: with no class the nginx controller
#     ignores the Ingress entirely and every curl returns 404
#   - pathType is REQUIRED on networking.k8s.io/v1 paths; Prefix here
#   - backend port is written as service.port.number (not servicePort)
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: web-ingress
  namespace: ingress-demo
spec:
  ingressClassName: nginx
  rules:
  - host: v1.shop.local
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: web-v1-svc
            port:
              number: 80
  - host: v2.shop.local
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: web-v2-svc
            port:
              number: 80
EOF

# test exactly like the verifier: Host header against the controller's
# HTTP NodePort (the controller takes a few seconds to load the rules)
NODEPORT=$(kubectl get svc ingress-nginx-controller -n ingress-nginx \
  -o jsonpath='{.spec.ports[?(@.name=="http")].nodePort}')
echo "waiting for the controller to pick up the rules..."
for i in $(seq 1 10); do
  OUT=$(curl -s --max-time 3 -H "Host: v1.shop.local" "http://127.0.0.1:$NODEPORT/" 2>/dev/null || true)
  echo "$OUT" | grep -q "app-v1" && break
  sleep 3
done

curl -s -H "Host: v1.shop.local" "http://127.0.0.1:$NODEPORT/"
curl -s -H "Host: v2.shop.local" "http://127.0.0.1:$NODEPORT/"
echo "done; run: bash lab.sh verify"
