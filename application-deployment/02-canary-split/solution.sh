#!/usr/bin/env bash
# Scenario 02 solution.
# The reasoning you would walk in the exam:
#   kubectl get svc app-svc -n deploy -o yaml      # selector: app=frontend ONLY
#   -> any pod with app=frontend joins the endpoint pool, whatever
#      deployment owns it. That IS the plain-Service canary pattern.
#   kubectl get deploy app-stable -n deploy -o yaml # copy the shape, change
#      name, image, replicas, and track label
# Traps:
#   - the canary deployment's selector must include track=canary; if it
#     selected only app=frontend it would try to adopt stable's pods
#   - replicas: 1 is what makes the split ~20% (4:1); scaling stable or
#     editing the service violates the constraints
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-canary
  namespace: deploy
spec:
  replicas: 1
  selector:
    matchLabels:
      app: frontend
      track: canary
  template:
    metadata:
      labels:
        app: frontend        # joins app-svc's endpoint pool
        track: canary        # keeps the canary distinguishable from stable
    spec:
      containers:
      - name: app
        image: nginx:1.29
        ports:
        - containerPort: 80
EOF

kubectl rollout status deployment/app-canary -n deploy --timeout=180s

# 5 endpoints = 4 stable + 1 canary = ~20% canary traffic
kubectl get endpoints app-svc -n deploy
echo "done; run: bash lab.sh verify"
