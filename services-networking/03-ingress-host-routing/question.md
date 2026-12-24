# Scenario 03: Route two hosts through one Ingress

**Domain:** Services & Networking | **Difficulty:** Hard | **Time:** ~15 min
**Requires:** internet access; setup installs the ingress-nginx controller if absent.

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (controller up, both apps answering). Start your timer!`

## Task

Namespace `ingress-demo` runs two versions of a shop frontend, each
behind its own ClusterIP service:

- Deployment `web-v1` behind Service `web-v1-svc` (port 80)
- Deployment `web-v2` behind Service `web-v2-svc` (port 80)

Create an Ingress named `web-ingress` in namespace `ingress-demo`
that routes by hostname:

- `v1.shop.local` -> `web-v1-svc` port 80
- `v2.shop.local` -> `web-v2-svc` port 80

Both rules use path `/` with `pathType: Prefix`, and the Ingress must
reference the `nginx` ingress class via `ingressClassName`.

Constraints:
- Do NOT modify the deployments or services; only add the Ingress.

You can test your work the same way the verifier does: curl the
controller's HTTP NodePort with a `Host:` header.

## Acceptance criteria

- [ ] Ingress `web-ingress` exists in `ingress-demo` with `ingressClassName: nginx`
- [ ] Rule 1: host `v1.shop.local`, path `/`, pathType `Prefix`, backend `web-v1-svc:80`
- [ ] Rule 2: host `v2.shop.local`, path `/`, pathType `Prefix`, backend `web-v2-svc:80`
- [ ] `curl -H "Host: v1.shop.local" http://127.0.0.1:<nodePort>/` returns `app-v1`
- [ ] `curl -H "Host: v2.shop.local" http://127.0.0.1:<nodePort>/` returns `app-v2`

## Hints

<details><summary>Hint 1: where to look</summary>
Docs search "Ingress" and copy the name-based virtual hosting example;
it already has two hosts with one backend each. The class name you
must reference is whatever `kubectl get ingressclass` shows (here:
nginx).
</details>

<details><summary>Hint 2: testing it</summary>
Find the controller's HTTP NodePort with
`kubectl get svc ingress-nginx-controller -n ingress-nginx`, then
test exactly like the verifier:
`curl -s -H "Host: v1.shop.local" http://127.0.0.1:<nodePort>/`.
A 404 from nginx means the controller answered but no rule matched
(wrong host, wrong class, or the config needs a few seconds to load).
</details>
