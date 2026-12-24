# Scenario 03: Deployment shows 0 pods in a quota-locked namespace

**Domain:** Application Environment, Configuration and Security | **Difficulty:** Medium | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (FailedCreate confirmed). Start your timer!`

## Task

The platform team enforces a ResourceQuota `compute-quota` in namespace
`quota-ns`. A teammate deployed `api` (2 replicas) there and reports
"the deployment is green in CI but shows 0 pods in the cluster".

1. Find out WHY no pods exist and save the quota-related error message
   (the event line containing `failed quota`) to
   `/root/quota-error.txt` on controlplane.

2. Fix the `api` deployment by setting EXACTLY these container
   resources:
   - requests: cpu `200m`, memory `128Mi`
   - limits: cpu `500m`, memory `256Mi`

3. Both replicas must reach Ready.

Constraints:
- Do NOT edit or delete the ResourceQuota `compute-quota`.
- Do NOT delete and recreate the deployment; fix the existing object.
- Resource values are graded exactly.

## Acceptance criteria

- [ ] `/root/quota-error.txt` contains the `failed quota` error line
- [ ] container requests are cpu=200m, memory=128Mi
- [ ] container limits are cpu=500m, memory=256Mi
- [ ] deployment `api` has 2 ready replicas
- [ ] `compute-quota` untouched, its used requests.cpu shows 400m
- [ ] the original deployment object was fixed, not replaced

## Hints

<details><summary>Hint 1: the deployment has no events, where is the error?</summary>
Pods are created by the REPLICASET, so quota rejections land there:
`kubectl describe rs -n quota-ns` shows a FailedCreate event with the
full reason. `kubectl get events -n quota-ns` lists the same line.
When a namespace quota covers cpu/memory, every pod must declare those
resources or the API server refuses to create it.
</details>

<details><summary>Hint 2: setting resources without YAML surgery</summary>
`kubectl set resources deployment api -n quota-ns
--requests=cpu=200m,memory=128Mi --limits=cpu=500m,memory=256Mi`
patches the pod template in one line; the replicaset then creates the
pods, no restart needed.
</details>
