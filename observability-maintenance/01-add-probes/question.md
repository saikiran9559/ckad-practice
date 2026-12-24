# Scenario 01: Add readiness and liveness probes

**Domain:** Observability and Maintenance | **Difficulty:** Easy | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (deployment api running, no probes). Start your timer!`

## Task

The team shipped Deployment `api` in namespace `observe` (nginx, 2
replicas) without any health checks. Rollouts look "done" even when
nginx is not actually serving yet, and a wedged container is never
restarted.

Edit the `api` container of the deployment and add exactly:

- a readinessProbe: httpGet on path `/`, port `80`,
  `initialDelaySeconds: 5`, `periodSeconds: 10`
- a livenessProbe: tcpSocket on port `80`,
  `initialDelaySeconds: 15`, `periodSeconds: 20`

The deployment must finish rolling out with 2 ready replicas.

Constraints:
- Do NOT change the image, replica count, or container name.
- Probe fields are graded exactly as dictated above.

## Acceptance criteria

- [ ] readinessProbe: httpGet path `/` port `80`, initialDelaySeconds 5, periodSeconds 10
- [ ] livenessProbe: tcpSocket port `80`, initialDelaySeconds 15, periodSeconds 20
- [ ] deployment `api` has 2 ready replicas after the rollout

## Hints

<details><summary>Hint 1: where is this documented?</summary>
Search kubernetes.io for "Configure Liveness, Readiness and Startup
Probes". The page has copy-paste httpGet and tcpSocket examples; you
only adapt port, path, and the two timing fields.
</details>

<details><summary>Hint 2: where do the probes go?</summary>
`kubectl edit deployment api -n observe`. Both probes live under
`spec.template.spec.containers[0]`, as siblings of `image:`. Saving
the edit triggers a new rollout automatically; watch it with
`kubectl rollout status deployment/api -n observe`.
</details>
