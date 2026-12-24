# Scenario 02: Lock the namespace down (default-deny + one allow)

**Domain:** Services & Networking | **Difficulty:** Hard | **Time:** ~15 min

> **Note:** this scenario needs a CNI that ENFORCES NetworkPolicy. The
> KillerCoda kubeadm playgrounds ship one; plain flannel would accept
> the objects but never enforce them, so the traffic checks would lie.

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (baseline traffic confirmed open). Start your timer!`

## Task

Namespace `netpol` runs three pods:

- `db` (nginx, label `role=db`)
- `backend` (label `role=backend`)
- `frontend` (label `role=frontend`)

Right now every pod can talk to every other pod. Lock the namespace
down:

1. Create a NetworkPolicy named `default-deny-ingress` in namespace
   `netpol` that selects ALL pods (empty podSelector), lists `Ingress`
   in policyTypes, and allows nothing in.
2. Create a NetworkPolicy named `allow-backend-to-db` in namespace
   `netpol` that selects the `role=db` pods and allows ingress ONLY
   from pods labelled `role=backend` in the same namespace, on TCP
   port 80.

Constraints:
- Do NOT change any pod labels.
- Exactly these two policies, with exactly these names.

## Acceptance criteria

- [ ] NetworkPolicy `default-deny-ingress` exists: empty podSelector, policyTypes [Ingress], no ingress rules
- [ ] NetworkPolicy `allow-backend-to-db` exists: podSelector `role=db`, from podSelector `role=backend`, TCP port 80
- [ ] `backend` can still fetch the db pod over HTTP
- [ ] `frontend` can no longer reach the db pod
- [ ] Pod labels unchanged

## Hints

<details><summary>Hint 1: where to look</summary>
Docs search: "Network Policies". The page carries a ready-made
"Default deny all ingress traffic" example; copy it verbatim and only
change the namespace. The allow policy follows the big example at the
top of the same page.
</details>

<details><summary>Hint 2: the mechanism</summary>
In the allow policy, a `from.podSelector` WITHOUT a namespaceSelector
already means "pods in the same namespace"; do not add one. Watch the
indentation: the `ports:` block sits beside `from:`, not inside it.
</details>
