# Scenario 01: Wire config, secrets and a security context

**Domain:** Application Environment, Configuration and Security | **Difficulty:** Medium | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The `secure-app` namespace exists but is empty. Build the following,
exactly as named:

1. A ConfigMap `app-settings` in namespace `secure-app` with keys:
   - `APP_MODE=production`
   - `APP_TIMEOUT=30`

2. A generic Secret `db-creds` in namespace `secure-app` with keys:
   - `username=admin`
   - `password=S3cretPw`

3. A pod `settings-pod` in namespace `secure-app`:
   - image `busybox:1.36`, command `sh -c 'sleep 3600'`
   - env var `APP_MODE` sourced FROM the ConfigMap key `APP_MODE`
     (not hardcoded)
   - ALL keys of secret `db-creds` loaded as env vars via `envFrom`
   - pod-level securityContext: `runAsUser: 1000`, `runAsNonRoot: true`
   - container-level securityContext: `allowPrivilegeEscalation: false`

Constraints:
- Env vars must reference the ConfigMap/Secret; hardcoded values fail.
- Object names, namespaces and key names are graded exactly.

## Acceptance criteria

- [ ] ConfigMap `app-settings` has APP_MODE=production, APP_TIMEOUT=30
- [ ] Secret `db-creds` decodes to username=admin, password=S3cretPw
- [ ] pod `settings-pod` is Running
- [ ] `APP_MODE` comes from the ConfigMap via valueFrom, `username` and
      `password` arrive via envFrom secretRef
- [ ] securityContext: runAsUser 1000 + runAsNonRoot true (pod level),
      allowPrivilegeEscalation false (container level)
- [ ] `id -u` inside the container prints 1000

## Hints

<details><summary>Hint 1: fast object creation and env wiring</summary>
`kubectl create configmap app-settings --from-literal=... -n secure-app`
and `kubectl create secret generic db-creds --from-literal=... -n
secure-app` build the sources in seconds. For the pod, search the docs
for "Define Environment Variables for a Container" and "envFrom"; grab
the valueFrom/configMapKeyRef and envFrom/secretRef snippets.
</details>

<details><summary>Hint 2: where each securityContext field lives</summary>
`runAsUser` and `runAsNonRoot` sit at POD level
(`spec.securityContext`). `allowPrivilegeEscalation` only exists at
CONTAINER level (`spec.containers[].securityContext`); putting it at
pod level is rejected by the API server.
</details>
