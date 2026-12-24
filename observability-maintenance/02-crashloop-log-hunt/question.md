# Scenario 02: CrashLoopBackOff log hunt

**Domain:** Observability and Maintenance | **Difficulty:** Medium | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (payment confirmed crashing). Start your timer!`

## Task

Deployment `payment` in namespace `observe` keeps crash looping and
nobody knows why. You have two jobs:

1. Find the exact error line the crashing container prints and save
   that line VERBATIM (the whole line, nothing else) to
   `/root/payment-error.txt` on the controlplane node.
2. Fix the deployment: the service needs the environment variable
   `DB_HOST` set to `mysql.observe.svc.cluster.local`. After the fix
   the pod must run cleanly (1 ready replica, fresh pod with 0
   restarts).

Constraints:
- Do NOT change the container command or image; the script itself is
  correct, it is the environment that is missing.
- Do NOT delete and recreate the deployment; fix it in place.

## Acceptance criteria

- [ ] `/root/payment-error.txt` contains exactly the error line from the logs
- [ ] deployment `payment` sets env `DB_HOST=mysql.observe.svc.cluster.local`
- [ ] deployment `payment` has 1 ready replica
- [ ] the current pod has 0 restarts (fresh pod from the fixed template)
- [ ] container command untouched

## Hints

<details><summary>Hint 1: where is the error?</summary>
`kubectl logs deploy/payment -n observe`. The container writes the
error to stderr, but stderr lands in the same log stream as stdout,
so plain logs shows it. If the container is mid-restart and logs come
back empty, add `--previous` to read the last crashed attempt.
</details>

<details><summary>Hint 2: fixing the env without touching the command</summary>
`kubectl set env deployment/payment DB_HOST=... -n observe` edits only
the env section of the pod template and triggers a fresh rollout; the
old crashing pod is replaced by a new one with 0 restarts. Redirect
the log line with `grep FATAL > /root/payment-error.txt` so it lands
verbatim.
</details>
