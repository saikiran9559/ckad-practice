#!/usr/bin/env bash
# Scenario 01 solution.
# The exam flow you would walk:
#   kubectl get deploy web -n deploy -o yaml          # confirm current strategy and image
#   (strategy lives under .spec.strategy; docs search: "deployment strategy maxSurge")
#   kubectl rollout status deployment/web -n deploy   # follow each rollout live
#   kubectl rollout history deployment web -n deploy  # revisions pile up: 1 setup, 2 good, 3 bogus
#   kubectl get pods -n deploy                        # during rev3: ONE new pod ErrImagePull,
#                                                     # all 3 old pods still Running, because
#                                                     # maxUnavailable=0 forbids killing a healthy pod
#   kubectl rollout undo deployment/web -n deploy     # redeploys rev2's template as rev4
set -euo pipefail

# step 1: strategy. A patch avoids an interactive edit; strategy changes
# do NOT touch the pod template, so this creates no new revision.
kubectl patch deployment web -n deploy --type merge -p \
  '{"spec":{"strategy":{"type":"RollingUpdate","rollingUpdate":{"maxSurge":1,"maxUnavailable":0}}}}'

# step 2: the good update (revision 2)
kubectl set image deployment/web web=nginx:1.29 -n deploy
kubectl rollout status deployment/web -n deploy --timeout=180s

# step 3: the broken update (revision 3). rollout status will hang on
# the ErrImagePull pod; the timeout stands in for the Ctrl-C you would
# hit in the exam after seeing it stick.
kubectl set image deployment/web web=nginx:1.99-bogus -n deploy
kubectl rollout status deployment/web -n deploy --timeout=30s || true
echo "--- stuck rollout: one bogus pod, three healthy ones still serving ---"
kubectl get pods -n deploy

# step 4: undo (revision 4 = revision 2's template, i.e. nginx:1.29)
kubectl rollout undo deployment/web -n deploy
kubectl rollout status deployment/web -n deploy --timeout=180s

kubectl rollout history deployment web -n deploy
kubectl get deploy web -n deploy
echo "done; run: bash lab.sh verify"
