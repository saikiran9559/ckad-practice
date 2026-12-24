# Scenario 04: Find the resource hog with kubectl top

**Domain:** Observability and Maintenance | **Difficulty:** Medium | **Time:** ~12 min
**Requires:** internet access (setup installs metrics-server if it is missing; current KillerCoda kubeadm playgrounds have it)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (metrics flowing for the stress pods). Start your timer!`

## Task

Namespace `observe` runs three deployments: `stress-a`, `stress-b`,
and `stress-c`. One of them is burning CPU and the on-call needs the
exact offender written down.

Using only the built-in monitoring CLI:

1. Find the pod in namespace `observe` consuming the MOST CPU and
   write its exact pod name (the full generated name, e.g.
   `stress-x-6d9f...-abcde`) to `/root/top-cpu-pod.txt`.
2. Write the name of the NODE with the highest CPU usage to
   `/root/top-node.txt`.

Constraints:
- Each file contains exactly one name, nothing else.
- Do not modify, scale, or restart the stress deployments.

## Acceptance criteria

- [ ] `/root/top-cpu-pod.txt` holds the name of the top-CPU pod in `observe`, and that pod exists
- [ ] `/root/top-node.txt` holds the name of an actual cluster node, the one highest in `kubectl top node`
- [ ] the recorded pod really is the current top CPU consumer in the namespace

## Hints

<details><summary>Hint 1: which command reads usage?</summary>
`kubectl top pods -n observe` (metrics-server is installed; metrics
can lag ~30s after pod start). Add `--no-headers` and pipe through
`sort -k2 -nr | head -1` to rank by the CPU column.
</details>

<details><summary>Hint 2: getting the files right</summary>
`kubectl top node` shows per-node usage; on a 1-node playground there
is only one row, but still read it from the command. Write ONLY the
NAME column, e.g.
`kubectl top pods -n observe --no-headers | sort -k2 -nr | head -1 | awk '{print $1}' > /root/top-cpu-pod.txt`.
</details>
