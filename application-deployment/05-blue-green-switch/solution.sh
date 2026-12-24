#!/usr/bin/env bash
# Scenario 05 solution.
# The exam flow you would walk:
#   kubectl get deploy,svc -n deploy -o wide          # blue serving, selector version=blue
#   kubectl get svc shop-svc -n deploy -o yaml        # selector: app=shop, version=blue
#   (create green at FULL capacity, wait Ready, THEN flip the selector;
#    flipping first would route traffic to unready pods)
#   kubectl get endpoints shop-svc -n deploy          # proof of who gets traffic
# Trap: the green pods must carry BOTH labels (app=shop AND
# version=green); a missing app=shop would leave the service with
# zero endpoints after the flip.
set -euo pipefail

# step 1: green deployment, full capacity, both labels
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: app-green
  namespace: deploy
spec:
  replicas: 2
  selector:
    matchLabels:
      app: shop
      version: green
  template:
    metadata:
      labels:
        app: shop
        version: green
    spec:
      containers:
      - name: app
        image: nginx:1.29
        ports:
        - containerPort: 80
EOF

# step 2: wait until green is FULLY ready before touching traffic
kubectl rollout status deployment/app-green -n deploy --timeout=180s

# step 3: the cutover is one atomic selector patch; ports untouched
kubectl patch svc shop-svc -n deploy -p \
  '{"spec":{"selector":{"app":"shop","version":"green"}}}'

# step 4: prove the endpoints now point at green (and blue still runs)
sleep 3
kubectl get endpoints shop-svc -n deploy
kubectl get pods -n deploy -l version=green -o wide
kubectl get deploy app-blue -n deploy

echo "done; run: bash lab.sh verify"
