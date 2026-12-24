# Application Deployment practice scenarios

Self-contained drills for the CKAD Application Deployment domain
(20%), built for the KillerCoda `kubernetes-kubeadm-1node`
playground (any kubeadm cluster works).

How to run one scenario:

1. Open the playground, clone/copy this folder onto controlplane.
2. `bash <scenario>/lab.sh setup` and wait for "Environment ready".
3. Read `<scenario>/question.md`, start a timer, do the task.
4. `bash <scenario>/lab.sh verify` grades you: every line pass/fail,
   exit code 0 = all green.
5. `bash <scenario>/lab.sh cleanup` removes everything the scenario
   created (the scenarios share the `deploy` namespace; cleanup
   drops it once it is empty) so the next drill starts clean.

| # | Scenario | Drills | Time |
|---|---|---|---|
| 01 | rolling-update-rollback | RollingUpdate strategy, stuck rollout, rollout undo | 12 min |
| 02 | canary-split | canary deployment behind one Service via labels and replica ratio | 12 min |
| 03 | helm-release | helm repo add, install with --set, upgrade, revision check | 12 min |
| 04 | kustomize-overlay | kustomize prod overlay: namePrefix, namespace, replicas, image retag | 12 min |
| 05 | blue-green-switch | blue/green release via an atomic Service selector flip | 10 min |

Each scenario also ships a `solution.sh`: the full worked answer,
runnable end to end (lab.sh setup -> solution.sh -> lab.sh verify
goes green). Only open it AFTER your own attempt + verify run; the
comments inside carry the reasoning and the traps, not just the
commands.

Rules of the game: no peeking at the verifier or solution.sh before
finishing, kubernetes.io docs allowed, notes not. Setup scripts are
idempotent; rerun them to reset a scenario.
