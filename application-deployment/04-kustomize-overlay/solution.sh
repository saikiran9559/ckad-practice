#!/usr/bin/env bash
# Scenario 04 solution.
# The exam flow you would walk:
#   cat /root/kustom/base/kustomization.yaml       # see what the base ships
#   kubectl kustomize /root/kustom/base            # render it: web, 1 replica, nginx:1.27
#   mkdir -p overlays/prod + write kustomization   # docs search: "kustomization" file reference
#   kubectl kustomize /root/kustom/overlays/prod   # DRY RUN the render after every edit
#   kubectl apply -k /root/kustom/overlays/prod
# Traps:
#   - replicas/images transformers match the BASE names (web, nginx),
#     not the prefixed ones; namePrefix renames afterwards.
#   - resources path is relative to the overlay dir: ../../base.
set -euo pipefail

mkdir -p /root/kustom/overlays/prod

cat > /root/kustom/overlays/prod/kustomization.yaml <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

resources:
  - ../../base

namespace: deploy
namePrefix: prod-

replicas:
  - name: web          # BASE name, prefix applies later
    count: 3

images:
  - name: nginx        # matches the image name in the base container
    newTag: "1.29"
EOF

# preview, then apply
kubectl kustomize /root/kustom/overlays/prod
kubectl apply -k /root/kustom/overlays/prod

kubectl rollout status deployment/prod-web -n deploy --timeout=180s
kubectl get deploy,svc -n deploy

echo "done; run: bash lab.sh verify"
