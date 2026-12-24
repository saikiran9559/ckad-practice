# Observability and Maintenance practice scenarios

Self-contained drills for the CKAD Application Observability and
Maintenance domain (15%), built for the KillerCoda
`kubernetes-kubeadm-1node` playground (any kubeadm cluster works).

How to run one scenario:

1. Open the playground, clone/copy this folder onto controlplane.
2. `bash <scenario>/lab.sh setup` and wait for "Environment ready".
3. Read `<scenario>/question.md`, start a timer, do the task.
4. `bash <scenario>/lab.sh verify` grades you: every line pass/fail,
   exit code 0 = all green.
5. `bash <scenario>/lab.sh cleanup` removes everything the scenario
   created (objects, namespaces, answer files in /root) so the next
   drill starts clean.

| # | Scenario | Drills | Time |
|---|---|---|---|
| 01 | add-probes | add dictated readiness and liveness probes to a deployment | 10 min |
| 02 | crashloop-log-hunt | extract the error line from a CrashLoopBackOff, fix the env | 12 min |
| 03 | api-deprecations | port a manifest off unserved beta apiVersions, add the required selector | 10 min |
| 04 | top-resource-hunt | rank CPU usage with kubectl top, record the offender (installs metrics-server) | 12 min |

Each scenario also ships a `solution.sh`: the full worked answer,
runnable end to end (lab.sh setup -> solution.sh -> lab.sh verify goes
green). Only open it AFTER your own attempt + verify run; the
comments inside carry the diagnosis path and the traps, not just
the commands.

Rules of the game: no peeking at the verifier or solution.sh before
finishing, kubernetes.io docs allowed, notes not. Setup scripts are
idempotent; rerun them to reset a scenario.
