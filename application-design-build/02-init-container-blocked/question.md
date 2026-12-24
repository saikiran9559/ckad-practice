# Scenario 02: web-app never starts (init container blocked)

**Domain:** Application Design and Build | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (pod confirmed stuck). Start your timer!`

## Task

A teammate deployed pod `web-app` in namespace `design`. It has an
init container that is supposed to stage a config file for the nginx
main container, but the pod has been stuck for minutes and never
reaches Running.

Make `web-app` reach Running.

Constraints:
- Do NOT delete, edit, or recreate the pod `web-app`.
- Do NOT modify or delete the existing ConfigMap `app-cfg`.

## Acceptance criteria

- [ ] pod `web-app` is Running (same pod, not recreated)
- [ ] init container `init-config` terminated with reason Completed
- [ ] ConfigMap `app-config` exists with key `app.properties` set to
      `mode=production`
- [ ] ConfigMap `app-cfg` is still present and untouched

## Hints

<details><summary>Hint 1: where to look</summary>
`kubectl describe pod web-app -n design` and read the Events at the
bottom. FailedMount tells you exactly which volume source the kubelet
cannot find.
</details>

<details><summary>Hint 2: the mechanism</summary>
The pod spec references a volume source by name, and that object must
exist in the same namespace. Create the missing object with the name
the pod expects (copy the data the teammate clearly intended, see the
look-alike ConfigMap); the kubelet retries the mount by itself, no
pod restart needed. It can take up to a minute or two to recover.
</details>
