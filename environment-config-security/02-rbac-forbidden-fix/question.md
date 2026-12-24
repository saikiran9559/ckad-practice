# Scenario 02: The app gets HTTP 403 from the API (RBAC)

**Domain:** Application Environment, Configuration and Security | **Difficulty:** Medium | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (403 confirmed in the app logs). Start your timer!`

## Task

Deployment `inventory-api` in namespace `secure-app` polls the
Kubernetes API every 10 seconds to list the ConfigMaps in its own
namespace, using its ServiceAccount `inventory-sa`. Its logs show:

```
configmap list returned HTTP 403
```

Grant the app exactly the access it needs, nothing more:

- Create Role `configmap-reader` in namespace `secure-app` allowing
  ONLY the verbs `get` and `list` on `configmaps`.
- Create RoleBinding `inventory-sa-binding` in namespace `secure-app`
  binding that Role to ServiceAccount `inventory-sa`.
- Wait until the app logs show `configmap list returned HTTP 200`.

Constraints:
- Do NOT touch the Deployment or the ServiceAccount.
- Do NOT use a ClusterRole/ClusterRoleBinding.
- Extra verbs (watch, *, ...) or extra resources fail verification.

## Acceptance criteria

- [ ] Role `configmap-reader` grants exactly get+list on configmaps
- [ ] RoleBinding `inventory-sa-binding` binds the Role to
      ServiceAccount `inventory-sa` in `secure-app`
- [ ] Deployment `inventory-api` untouched (same object as setup created)
- [ ] latest app log line shows `configmap list returned HTTP 200`

## Hints

<details><summary>Hint 1: what does 403 mean here?</summary>
403 is authenticated but NOT authorized: the API knows who is calling
and says no. Find the identity with
`kubectl get pod -n secure-app -o yaml | grep serviceAccountName`,
then test the exact permission:
`kubectl auth can-i list configmaps -n secure-app --as=system:serviceaccount:secure-app:inventory-sa`
</details>

<details><summary>Hint 2: fastest fix</summary>
Both objects are one-liners:
`kubectl create role ... --verb=... --resource=... -n secure-app` and
`kubectl create rolebinding ... --role=... --serviceaccount=<ns>:<sa> -n secure-app`.
RBAC is additive and evaluated per request; no pod restart is needed,
the next poll (max 10s) already returns 200.
</details>
