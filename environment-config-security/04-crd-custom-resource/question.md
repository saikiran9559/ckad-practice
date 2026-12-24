# Scenario 04: Discover a CRD and create a custom resource

**Domain:** Application Environment, Configuration and Security | **Difficulty:** Medium | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (CRD Established). Start your timer!`

## Task

The platform team installed a new CustomResourceDefinition in the
cluster for scheduling CronTab-style jobs. You have to start using it.

1. Discover the CRD and write its FULL name (the `<plural>.<group>`
   form, exactly as `kubectl get crd` prints it) to
   `/root/crd-name.txt` on controlplane.

2. Inspect its schema (`kubectl explain` works on custom resources
   too) to learn the spec fields.

3. Create a custom resource of that kind named `backup-job` in
   namespace `secure-app` with:
   - `spec.cronSpec: "*/5 * * * *"`
   - `spec.image: busybox:1.36`
   - `spec.replicas: 2`

Constraints:
- Do NOT modify the CRD itself.
- Names, namespace and spec values are graded exactly.

## Acceptance criteria

- [ ] `/root/crd-name.txt` contains exactly the CRD's full name
- [ ] custom resource `backup-job` exists in namespace `secure-app`
- [ ] `spec.cronSpec` is `*/5 * * * *`
- [ ] `spec.image` is `busybox:1.36`
- [ ] `spec.replicas` is `2`
- [ ] the resource is reachable via its shortname (`kubectl get ct`)

## Hints

<details><summary>Hint 1: discovering what got installed</summary>
`kubectl get crd` lists every CRD; non-core groups like
`*.example.com` stand out. `kubectl api-resources | grep -i crontab`
shows the KIND, APIVERSION and SHORTNAMES in one line, which is
everything the manifest needs.
</details>

<details><summary>Hint 2: writing the CR manifest</summary>
A custom resource is plain YAML: `apiVersion: <group>/<version>`,
`kind: <Kind>`, metadata, then the spec fields.
`kubectl explain crontab.spec` confirms the exact field names
(cronSpec, image, replicas). There is no generator; `kubectl create`
has no subcommand for custom kinds, so apply a small YAML file.
</details>
