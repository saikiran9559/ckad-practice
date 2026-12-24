# Application Environment, Configuration and Security practice scenarios

Self-contained drills for the CKAD domain Application Environment,
Configuration and Security (25%), built for the KillerCoda
`kubernetes-kubeadm-1node` playground (any kubeadm cluster works).

How to run one scenario:

1. Open the playground, clone/copy this folder onto controlplane.
2. `bash <scenario>/lab.sh setup` and wait for "Environment ready".
3. Read `<scenario>/question.md`, start a timer, do the task.
4. `bash <scenario>/lab.sh verify` grades you: every line pass/fail,
   exit code 0 = all green.
5. `bash <scenario>/lab.sh cleanup` removes everything the scenario
   created (objects, namespaces, /tmp markers) so the next drill
   starts clean.

| # | Scenario | Drills | Time |
|---|---|---|---|
| 01 | config-secret-securitycontext | build ConfigMap + Secret env wiring and a securityContext | 12 min |
| 02 | rbac-forbidden-fix | diagnose HTTP 403 from the API, grant least-privilege RBAC | 12 min |
| 03 | quota-blocked-deployment | hunt a failed-quota event, set exact requests/limits | 12 min |
| 04 | crd-custom-resource | discover a CRD, explain its schema, create a CR | 12 min |

Each scenario also ships a `solution.sh`: the full worked answer,
runnable end to end (lab.sh setup -> solution.sh -> lab.sh verify goes
green). Only open it AFTER your own attempt + verify run; the comments
inside carry the diagnosis path and the traps, not just the commands.

Rules of the game: no peeking at the verifier or solution.sh before
finishing, kubernetes.io docs allowed, notes not. Setup scripts are
idempotent; rerun them to reset a scenario.
