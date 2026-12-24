# Application Design and Build practice scenarios

Self-contained drills for the CKAD Application Design and Build
domain (20%), built for the KillerCoda `kubernetes-kubeadm-1node`
playground (any kubeadm cluster works).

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
| 01 | cronjob-and-manual-job | build a CronJob to spec, trigger it as a one-off Job | 10 min |
| 02 | init-container-blocked | diagnose a pod stuck on a missing volume source | 10 min |
| 03 | sidecar-logging | native sidecar (initContainer + restartPolicy Always) streaming a file log | 12 min |
| 04 | build-container-image | write a Containerfile, build and export an image (podman/docker) | 12 min |
| 05 | pvc-persistent-storage | PVC on the default class, prove data survives pod recreation | 12 min |
| 06 | daemonset-every-node | DaemonSet with a control-plane toleration on all nodes | 8 min |

Each scenario also ships a `solution.sh`: the full worked answer,
runnable end to end (lab.sh setup -> solution.sh -> lab.sh verify goes
green). Only open it AFTER your own attempt + verify run; the
comments inside carry the diagnosis path and the traps, not just
the commands.

Rules of the game: no peeking at the verifier or solution.sh before
finishing, kubernetes.io docs allowed, notes not. Setup scripts are
idempotent; rerun them to reset a scenario.
