# Scenario 03: Install and upgrade a Helm release

**Domain:** Application Deployment | **Difficulty:** Medium | **Time:** ~12 min
**Requires:** helm binary and internet access (both present on KillerCoda kubeadm playgrounds)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (helm present, no frontend release). Start your timer!`

## Task

The team ships its frontend with the public `podinfo` chart. Do the
following IN ORDER:

1. Add the chart repository named `podinfo` at
   `https://stefanprodan.github.io/podinfo` and update your repos.
2. Install a release named `frontend` from chart `podinfo/podinfo`
   into namespace `deploy`, setting `replicaCount=2` on the command
   line.
3. Marketing wants a banner: UPGRADE the release so the value
   `ui.message` becomes `v2 rollout`, while `replicaCount` stays 2.
4. List the releases in namespace `deploy` and confirm the release
   is at revision 2.

Constraints:
- Do NOT edit the deployment the chart created with kubectl; every
  change goes through helm so the release history stays true.
- Keep the release name `frontend` and the repo name `podinfo`
  exactly as dictated.

## Acceptance criteria

- [ ] `helm list -n deploy` shows release `frontend` in state `deployed`
- [ ] the release is at revision 2 (install + one upgrade)
- [ ] `helm get values frontend -n deploy` shows replicaCount 2 and
      ui.message "v2 rollout"
- [ ] deployment `frontend-podinfo` has 2 ready replicas
- [ ] the pod template carries env `PODINFO_UI_MESSAGE=v2 rollout`

## Hints

<details><summary>Hint 1: repo and chart discovery</summary>
`helm repo add podinfo https://stefanprodan.github.io/podinfo`, then
`helm repo update`. `helm search repo podinfo` proves the chart is
visible. Install with
`helm install frontend podinfo/podinfo -n deploy --set replicaCount=2`.
</details>

<details><summary>Hint 2: my upgrade reset the replica count</summary>
`helm upgrade` starts from the chart defaults, NOT from your last
values: pass every value again
(`--set replicaCount=2 --set ui.message="v2 rollout"`) or add
`--reuse-values`. Check what the release really has with
`helm get values frontend -n deploy`.
</details>
