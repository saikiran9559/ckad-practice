# Scenario 01: Rolling update, broken image, rollback

**Domain:** Application Deployment | **Difficulty:** Medium | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (web is Running at revision 1). Start your timer!`

## Task

Namespace `deploy` runs Deployment `web` (image nginx:1.27, 3
replicas). Release day. Do the following IN ORDER:

1. Configure the update strategy: type `RollingUpdate` with
   `maxSurge: 1` and `maxUnavailable: 0`, so capacity never drops
   during a rollout.
2. Update the container image to `nginx:1.29` and wait until the
   rollout completes.
3. A teammate now ships a bad tag: update the image to
   `nginx:1.99-bogus`. Watch the rollout get stuck (the new pod
   sits in ErrImagePull while the old pods keep serving).
4. Roll the deployment back with `kubectl rollout undo` so it
   serves `nginx:1.29` again with all 3 replicas ready.

Constraints:
- Do NOT delete or recreate the deployment; the revision history
  must show the whole story.
- Fix the bad rollout with `rollout undo`, not by setting the image
  forward by hand.

## Acceptance criteria

- [ ] strategy is RollingUpdate with maxSurge=1, maxUnavailable=0
- [ ] container image is `nginx:1.29`
- [ ] 3 replicas ready AND 3 replicas updated
- [ ] revision history proves the broken rollout happened and was
      undone (revision >= 4)

## Hints

<details><summary>Hint 1: where do I see rollout progress and history?</summary>
`kubectl rollout status deployment/web -n deploy` follows a rollout
live (it never finishes for the bogus image; Ctrl-C out). `kubectl
rollout history deployment web -n deploy` lists the revisions, and
`kubectl describe deploy web -n deploy` shows the stuck new
ReplicaSet next to the healthy old one.
</details>

<details><summary>Hint 2: how do I get back to 1.29?</summary>
`kubectl rollout undo deployment/web -n deploy` re-deploys the
previous revision (the 1.29 template) as a NEW revision. With
maxUnavailable=0 the bad rollout never killed a healthy pod, so the
undo completes immediately.
</details>
