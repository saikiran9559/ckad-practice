#!/usr/bin/env bash
# Scenario 01 solution.
# This is a pure build task; the exam-speed path is:
#   kubectl create configmap / kubectl create secret   # one-liners, no YAML
#   docs search "Define Environment Variables for a Container"
#     -> valueFrom/configMapKeyRef snippet
#   docs search "envFrom"                               # secretRef block
#   docs search "security context"                      # pod vs container level
# Trap: runAsUser/runAsNonRoot belong at POD level, while
# allowPrivilegeEscalation is only valid at CONTAINER level; the API
# server rejects it under spec.securityContext.
set -euo pipefail

kubectl create configmap app-settings -n secure-app \
  --from-literal=APP_MODE=production \
  --from-literal=APP_TIMEOUT=30

kubectl create secret generic db-creds -n secure-app \
  --from-literal=username=admin \
  --from-literal=password=S3cretPw

kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: settings-pod
  namespace: secure-app
spec:
  securityContext:                     # pod level: who the processes run as
    runAsUser: 1000
    runAsNonRoot: true
  containers:
  - name: app
    image: busybox:1.36
    command: ["sh", "-c", "sleep 3600"]
    env:
    - name: APP_MODE                   # referenced, not hardcoded; verify checks this
      valueFrom:
        configMapKeyRef:
          name: app-settings
          key: APP_MODE
    envFrom:                           # every key of the secret becomes an env var
    - secretRef:
        name: db-creds
    securityContext:                   # container level: the only valid home for this field
      allowPrivilegeEscalation: false
EOF

kubectl wait --for=condition=Ready pod/settings-pod -n secure-app --timeout=60s

kubectl get configmap,secret,pod -n secure-app
echo "done; run: bash lab.sh verify"
