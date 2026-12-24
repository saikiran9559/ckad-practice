# Scenario 01: Service answers nobody (broken wiring)

**Domain:** Services & Networking | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (service confirmed to have no endpoints). Start your timer!`

## Task

Namespace `netfix` runs a Deployment `web` (2 nginx replicas) that is
fully healthy, plus a client pod `tester`. Yet this fails from the
tester pod:

```bash
kubectl exec tester -n netfix -- wget -qO- --timeout=2 http://web-svc.netfix.svc.cluster.local
```

Fix the SERVICE `web-svc` so the command above returns the nginx
welcome page.

Constraints:
- Do NOT modify the Deployment or its pods; they are correct.
- Do NOT delete and recreate the service under another name; fix
  `web-svc` itself (edit or delete/recreate with the same name).
- The service must keep listening on port 80.

## Acceptance criteria

- [ ] `web-svc` selector matches the web pods (`app=web`)
- [ ] `web-svc` targetPort is 80
- [ ] `web-svc` has 2 endpoint addresses
- [ ] Deployment `web` untouched (same UID as at setup)
- [ ] `wget` from `tester` to the service FQDN returns the nginx welcome page

## Hints

<details><summary>Hint 1: where to look</summary>
`kubectl get endpoints web-svc -n netfix` shows `<none>`. A service
with no endpoints means its selector matches no pods, or the ports do
not line up. Compare `kubectl get pods -n netfix --show-labels` with
`kubectl get svc web-svc -n netfix -o yaml` and check BOTH the
selector and the targetPort.
</details>

<details><summary>Hint 2: the mechanism</summary>
`kubectl edit svc web-svc -n netfix`: set the selector to the label
the pods actually carry, and the targetPort to the port nginx actually
listens on (80). Endpoints populate within a second or two; nothing
needs a restart.
</details>
