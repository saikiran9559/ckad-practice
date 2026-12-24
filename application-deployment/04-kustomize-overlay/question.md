# Scenario 04: Build a Kustomize prod overlay

**Domain:** Application Deployment | **Difficulty:** Medium | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (base manifests in /root/kustom/base). Start your timer!`

## Task

The team keeps raw manifests in `/root/kustom/base/`: a Deployment
`web` (nginx:1.27, 1 replica) and a Service `web-svc`, wired
together by a `kustomization.yaml`. Production needs its own
variant WITHOUT copying or editing the base.

Create an overlay at `/root/kustom/overlays/prod/kustomization.yaml`
that:

1. references `../../base`
2. deploys into namespace `deploy`
3. prefixes every object name with `prod-`
4. scales the web deployment to 3 replicas
5. retags the image to `nginx:1.29`

Then apply it with `kubectl apply -k /root/kustom/overlays/prod`.

Constraints:
- Do NOT modify, add, or delete ANY file under `/root/kustom/base/`;
  the overlay carries every prod difference.
- Create objects only via `kubectl apply -k`, not by hand.

## Acceptance criteria

- [ ] deployment `prod-web` exists in ns `deploy`, 3 replicas ready,
      image `nginx:1.29`
- [ ] service `prod-web-svc` exists in ns `deploy`
- [ ] `/root/kustom/overlays/prod/kustomization.yaml` exists and uses
      `namePrefix`
- [ ] nothing under `/root/kustom/base/` changed

## Hints

<details><summary>Hint 1: how do I see what the overlay renders?</summary>
`kubectl kustomize /root/kustom/overlays/prod` prints the final YAML
without applying; run it after every edit. Docs search:
"kustomization" (the file reference lists every field: resources,
namespace, namePrefix, images, replicas).
</details>

<details><summary>Hint 2: which name do the transformers target?</summary>
`images:` matches the image NAME (`nginx`) and sets `newTag`;
`replicas:` matches the resource's BASE name (`web`), not
`prod-web`: transformers run against the base objects before the
namePrefix renames them. Example:

```yaml
replicas:
  - name: web
    count: 3
images:
  - name: nginx
    newTag: "1.29"
```
</details>
