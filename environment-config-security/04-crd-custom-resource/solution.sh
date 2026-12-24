#!/usr/bin/env bash
# Scenario 04 solution.
# Discovery path you would walk in the exam:
#   kubectl get crd                                # crontabs.stable.example.com
#                                                  # (non-core groups stand out)
#   kubectl api-resources | grep -i crontab        # NAME crontabs, SHORTNAMES ct,
#                                                  # APIVERSION stable.example.com/v1,
#                                                  # KIND CronTab: the whole manifest header
#   kubectl explain crontab.spec                   # fields: cronSpec, image, replicas
# Trap: there is no kubectl create generator for custom kinds; the CR
# is hand-written YAML. apiVersion is <group>/<version>, NOT the CRD's
# full name.
set -euo pipefail

# part (a): save the full <plural>.<group> name
kubectl get crd crontabs.stable.example.com -o jsonpath='{.metadata.name}' \
  > /root/crd-name.txt
cat /root/crd-name.txt; echo ""

# part (b): schema check (shown for the record; output guides part c)
kubectl explain crontab.spec || true

# part (c): the custom resource, spec fields exactly as dictated
kubectl apply -f - <<'EOF'
apiVersion: stable.example.com/v1    # group/version, not the CRD name
kind: CronTab                        # spec.names.kind from the CRD
metadata:
  name: backup-job
  namespace: secure-app
spec:
  cronSpec: "*/5 * * * *"            # quoted: * would trip YAML otherwise
  image: busybox:1.36
  replicas: 2
EOF

kubectl get ct backup-job -n secure-app -o yaml | head -20
echo "done; run: bash lab.sh verify"
