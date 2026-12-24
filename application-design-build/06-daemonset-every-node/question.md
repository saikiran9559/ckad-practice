# Scenario 06: A monitor on every node

**Domain:** Application Design and Build | **Difficulty:** Easy | **Time:** ~8 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (namespace design is clean). Start your timer!`

## Task

Operations wants a lightweight monitor pod on EVERY node of the
cluster, including the control plane.

Create a DaemonSet `node-monitor` in namespace `design`:

- image: `busybox:1.36`
- command: `sh -c 'while true; do date; sleep 30; done'`
- it must also run on the control-plane node: add a toleration for
  key `node-role.kubernetes.io/control-plane`, effect `NoSchedule`,
  operator `Exists`

Constraints:
- Use a DaemonSet, not a Deployment with replicas.
- Do not remove the control-plane taint from the node.

## Acceptance criteria

- [ ] DaemonSet `node-monitor` exists in `design`, image `busybox:1.36`
- [ ] desired pod count equals the cluster's node count
- [ ] all DaemonSet pods are Ready (one per node, control plane
      included)
- [ ] the control-plane toleration is on the pod template

## Hints

<details><summary>Hint 1: generating the YAML</summary>
There is no `kubectl create daemonset`. Fastest path:
`kubectl create deployment node-monitor --image=busybox:1.36 --dry-run=client -o yaml`,
then change `kind: Deployment` to `kind: DaemonSet` and delete the
`replicas` and `strategy` fields (a DaemonSet has neither). Docs
search term: "DaemonSet".
</details>

<details><summary>Hint 2: it skips the control-plane node</summary>
`kubectl describe node | grep -i taint` shows
`node-role.kubernetes.io/control-plane:NoSchedule`. A DaemonSet still
respects taints; the pod template needs a matching toleration
(key + effect + operator Exists) for that node to get a pod.
</details>
