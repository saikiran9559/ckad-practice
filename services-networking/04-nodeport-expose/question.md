# Scenario 04: Expose the portal on a fixed NodePort

**Domain:** Services & Networking | **Difficulty:** Easy | **Time:** ~6 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (portal deployment running, not exposed). Start your timer!`

## Task

Namespace `netfix` runs a Deployment `portal` (2 nginx replicas,
listening on port 80). It is not reachable from outside the cluster
yet.

Expose it with a Service named `portal-svc` in namespace `netfix`:

- type `NodePort`
- port `80`, targetPort `80`
- node port fixed to exactly `30080`

When done, the app must answer on `http://<node-ip>:30080`.

## Acceptance criteria

- [ ] Service `portal-svc` exists in `netfix`, type `NodePort`
- [ ] port is 80, targetPort is 80, nodePort is exactly 30080
- [ ] selector matches the portal pods (`app=portal`)
- [ ] the service has 2 endpoint addresses
- [ ] `curl http://127.0.0.1:30080` returns the nginx welcome page

## Hints

<details><summary>Hint 1: the fast start</summary>
`kubectl expose deployment portal --name=portal-svc --type=NodePort
--port=80 -n netfix` builds the service with the right selector and
ports, but it assigns a RANDOM nodePort from the 30000-32767 range.
</details>

<details><summary>Hint 2: pinning the port</summary>
The fixed 30080 needs an edit: `kubectl edit svc portal-svc -n netfix`
and set `spec.ports[0].nodePort: 30080` (valid range 30000-32767).
Writing the full Service YAML with nodePort included from the start
works too.
</details>
