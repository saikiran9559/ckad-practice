# Scenario 05: Blue/green cutover on a Service selector

**Domain:** Application Deployment | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (blue serving behind shop-svc). Start your timer!`

## Task

Namespace `deploy` runs Deployment `app-blue` (nginx:1.27, 2
replicas, labels `app=shop`, `version=blue`) behind Service
`shop-svc`, whose selector is `app=shop` + `version=blue`. Ship the
green version with an instant rollback path:

1. Create Deployment `app-green` in ns `deploy`: image `nginx:1.29`,
   2 replicas, pod labels `app=shop` and `version=green`.
2. Wait until ALL green pods are Ready. Traffic must never hit an
   unready pod.
3. Cut over: change ONLY the `version` key of shop-svc's selector
   from `blue` to `green` (keep `app=shop`).
4. Leave `app-blue` running untouched; it is the rollback path.

Constraints:
- Do NOT modify, scale, or delete `app-blue`.
- Do NOT create a second service or change shop-svc's ports; the
  cutover is purely the selector flip.
- The green pods carry BOTH labels exactly as dictated.

## Acceptance criteria

- [ ] deployment `app-green` exists, image nginx:1.29, 2 ready
- [ ] shop-svc selector is exactly `app=shop` + `version=green`
- [ ] shop-svc endpoints are exactly the green pods' IPs
- [ ] `app-blue` untouched: same object, 2 ready, nginx:1.27

## Hints

<details><summary>Hint 1: what makes this "blue/green" and not a rolling update?</summary>
Both versions run at FULL capacity side by side; the switch is one
atomic Service selector edit (`kubectl edit svc shop-svc -n deploy`
or `kubectl patch svc shop-svc -n deploy -p
'{"spec":{"selector":{"app":"shop","version":"green"}}}'`). Rolling
back is flipping the selector to blue again.
</details>

<details><summary>Hint 2: how do I prove the cutover landed?</summary>
`kubectl get endpoints shop-svc -n deploy -o wide` lists the IPs the
service routes to; compare them with
`kubectl get pods -n deploy -l version=green -o wide`. If endpoints
are empty, the selector does not match the green pods' labels
exactly (both keys must match).
</details>
