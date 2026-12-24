#!/usr/bin/env bash
# Scenario 03 solution.
# Diagnosis path you would walk in the exam:
#   kubectl apply -f /root/legacy-app.yaml
#     -> error: no matches for kind "Deployment" in version "apps/v1beta1"
#        (and the same for batch/v1beta1 CronJob, policy/v1beta1 PDB)
#   kubectl api-resources | grep -iE 'deployment|cronjob|poddisruption'
#     -> shows the served groups: apps/v1, batch/v1, policy/v1
#   kubectl explain deployment | head -3
#     -> confirms VERSION: apps/v1 for this cluster
# Swap the three apiVersions, re-apply, and read the NEXT error:
#   The Deployment "legacy-web" is invalid: spec.selector: Required value
# apps/v1 made spec.selector mandatory and immutable; apps/v1beta1 used
# to default it from the template labels. Add selector.matchLabels
# matching the pod template (app: legacy-web) and apply again.
# In the exam you edit the file with vim; scripted here as a full
# rewrite producing the same end state.
set -euo pipefail

cat > /root/legacy-app.yaml <<'EOF'
apiVersion: apps/v1                     # FIX 1: was apps/v1beta1 (unserved)
kind: Deployment
metadata:
  name: legacy-web
  namespace: observe
spec:
  replicas: 2
  selector:                             # FIX 2: required in apps/v1,
    matchLabels:                        # must match the template labels
      app: legacy-web
  template:
    metadata:
      labels:
        app: legacy-web
    spec:
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: batch/v1                    # FIX 3: was batch/v1beta1 (unserved)
kind: CronJob
metadata:
  name: legacy-report
  namespace: observe
spec:
  schedule: "0 * * * *"
  jobTemplate:
    spec:
      template:
        spec:
          containers:
          - name: report
            image: busybox:1.36
            command: ["sh", "-c", "echo generating hourly report"]
          restartPolicy: OnFailure
---
apiVersion: policy/v1                   # FIX 4: was policy/v1beta1 (unserved)
kind: PodDisruptionBudget
metadata:
  name: legacy-pdb
  namespace: observe
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: legacy-web
EOF

kubectl apply -f /root/legacy-app.yaml
kubectl rollout status deployment/legacy-web -n observe --timeout=120s

kubectl get deployment,cronjob,pdb -n observe
echo "done; run: bash lab.sh verify"
