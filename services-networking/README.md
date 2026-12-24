# Services & Networking practice scenarios

Self-contained drills for the CKAD Services and Networking domain
(20%), built for the KillerCoda `kubernetes-kubeadm-1node` playground
(any kubeadm cluster works; scenario 02 additionally needs a CNI that
ENFORCES NetworkPolicy, which the KillerCoda playgrounds ship, and
scenario 03 needs internet access to install the ingress-nginx
controller on first run).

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
| 01 | broken-service | diagnose a service with no endpoints (selector + targetPort) | 10 min |
| 02 | networkpolicy-lockdown | build default-deny ingress plus a scoped allow policy | 15 min |
| 03 | ingress-host-routing | build a two-host Ingress behind ingress-nginx (setup installs it) | 15 min |
| 04 | nodeport-expose | expose a deployment on a fixed NodePort (30080) | 6 min |

Each scenario also ships a `solution.sh`: the full worked answer,
runnable end to end (lab.sh setup -> solution.sh -> lab.sh verify goes
green). Only open it AFTER your own attempt + verify run; the
comments inside carry the diagnosis path and the traps, not just
the commands.

Rules of the game: no peeking at the verifier or solution.sh before
finishing, kubernetes.io docs allowed, notes not. Setup scripts are
idempotent; rerun them to reset a scenario.
