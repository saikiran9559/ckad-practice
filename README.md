# CKAD practice scenarios

Graded, self-contained drills for the CKAD exam, organized per
curriculum domain. Built for the KillerCoda
`kubernetes-kubeadm-1node` playground; any kubeadm cluster works.

## Domains

| Folder | CKAD domain | Weight | Scenarios |
|---|---|---|---|
| [application-design-build](application-design-build/) | Application Design and Build | 20% | 6 |
| [application-deployment](application-deployment/) | Application Deployment | 20% | 5 |
| [observability-maintenance](observability-maintenance/) | Application Observability and Maintenance | 15% | 4 |
| [environment-config-security](environment-config-security/) | Application Environment, Configuration and Security | 25% | 4 |
| [services-networking](services-networking/) | Services and Networking | 20% | 4 |

Every competency on the official CKAD "Domains & Competencies" list
has at least one graded scenario: workload choice, sidecars and init
containers, image builds, volumes, rolling updates, canary and
blue/green, Helm, Kustomize, probes, logs, debugging, API
deprecations, kubectl top, ConfigMaps/Secrets, SecurityContext,
RBAC/ServiceAccounts, quotas, CRDs, Services, Ingress, and
NetworkPolicies.

Some scenarios have extra playground needs, called out in their
question.md "Requires" line: docker/podman (image build), helm plus
internet (Helm release), internet (metrics-server install, ingress
controller install), and a NetworkPolicy-enforcing CNI.

## How to run a scenario

1. Open the playground, clone/copy this repo onto controlplane.
2. `bash <domain>/<scenario>/lab.sh setup` and wait for
   "Environment ready".
3. Read `<scenario>/question.md`, start a timer, do the task.
4. `bash <domain>/<scenario>/lab.sh verify` grades you: every line
   pass/fail, exit code 0 = all green.
5. `bash <domain>/<scenario>/lab.sh cleanup` removes everything the
   scenario created so the next drill starts clean.

Each scenario also ships a `solution.sh`: the full worked answer,
runnable end to end (setup -> solution.sh -> verify goes green).
Only open it AFTER your own attempt + verify run; the comments
inside carry the diagnosis path and the traps, not just the
commands.

## Rules of the game

No peeking at the verifier or solution.sh before finishing.
kubernetes.io docs allowed, notes not. Setup scripts are
idempotent; rerun them to reset a scenario. Exam timing guidance
is in each question.md header; aim to finish under it.
