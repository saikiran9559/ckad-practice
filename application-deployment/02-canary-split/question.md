# Scenario 02: Canary release behind one Service

**Domain:** Application Deployment | **Difficulty:** Medium | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (app-svc has 4 stable endpoints). Start your timer!`

## Task

Namespace `deploy` runs Deployment `app-stable` (image nginx:1.27,
4 replicas, pod labels `app=frontend` and `track=stable`) behind
Service `app-svc` (ClusterIP, port 80), which selects pods by
`app=frontend` ONLY.

Ship a canary of the new build:

- Create Deployment `app-canary` in namespace `deploy`:
  - image `nginx:1.29`
  - exactly `1` replica
  - pod labels `app=frontend` AND `track=canary`
- Result: `app-svc` must route roughly 20% of its traffic to the
  canary (4 stable pods : 1 canary pod).

Constraints:
- Do NOT modify or recreate `app-stable`.
- Do NOT modify the Service.

## Acceptance criteria

- [ ] Deployment `app-canary` exists: image `nginx:1.29`, 1 replica
      ready, pod labels `app=frontend` and `track=canary`
- [ ] `app-stable` untouched (still 4 replicas of nginx:1.27, same
      object as setup created)
- [ ] `app-svc` untouched (selector is still only `app=frontend`)
- [ ] `app-svc` has exactly 5 ready endpoints

## Hints

<details><summary>Hint 1: how does the Service find the canary?</summary>
A Service routes to every pod matching its selector, across ALL
deployments. app-svc selects only `app=frontend`, so any pod
carrying that label joins the pool. Give the canary pods
`app=frontend` (to be selected) plus `track=canary` (to tell the
two groups apart). The canary deployment's own selector must match
its template labels; selecting on both labels keeps it from
adopting stable's pods.
</details>

<details><summary>Hint 2: where does the 20% come from?</summary>
With a plain Service there is no traffic-split API; the ratio IS
the replica ratio. 4 stable + 1 canary = 5 endpoints, so about 1 in
5 requests (20%) hits the canary. Check with:
`kubectl get endpoints app-svc -n deploy`.
</details>
