# Scenario 03: The manifest from the old cluster will not apply

**Domain:** Observability and Maintenance | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (legacy manifest confirmed rejected). Start your timer!`

## Task

A teammate copied `/root/legacy-app.yaml` from a cluster that was
retired years ago. It describes three objects for namespace `observe`:
Deployment `legacy-web`, CronJob `legacy-report`, and
PodDisruptionBudget `legacy-pdb`. On this cluster the apply fails
immediately.

Update `/root/legacy-app.yaml` IN PLACE so it uses the apiVersions this
cluster actually serves, then apply it so all three objects exist and
the deployment becomes ready.

Constraints:
- Fix the existing file at `/root/legacy-app.yaml`; the graded state is
  that file plus the live objects.
- Keep the object names, namespace, images, replica count, schedule,
  and minAvailable exactly as they are in the file.

## Acceptance criteria

- [ ] `/root/legacy-app.yaml` uses only currently served apiVersions (no beta groups left)
- [ ] Deployment `legacy-web` exists in `observe` with 2 ready replicas and selector `app=legacy-web`
- [ ] CronJob `legacy-report` exists with schedule `0 * * * *`
- [ ] PodDisruptionBudget `legacy-pdb` exists with `minAvailable: 1`

## Hints

<details><summary>Hint 1: what is the server telling you?</summary>
`kubectl apply -f /root/legacy-app.yaml` names the exact group/kind it
cannot match ("no matches for kind ... in version ..."). Find what IS
served with `kubectl api-resources | grep -i <kind>` or
`kubectl explain deployment` (the first line prints the served
group/version). Fix one document at a time and re-apply.
</details>

<details><summary>Hint 2: version swapped, still failing?</summary>
Read the NEW error carefully. `apps/v1` made `spec.selector` required;
the old `apps/v1beta1` file simply omitted it. Add
`selector.matchLabels` matching the pod template labels
(`app: legacy-web`) under the deployment's `spec`.
</details>
