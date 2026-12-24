# Scenario 03: Native sidecar log agent

**Domain:** Application Design and Build | **Difficulty:** Medium | **Time:** ~12 min
**Requires:** Kubernetes v1.29+ (native sidecar containers)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (namespace design is clean). Start your timer!`

## Task

An app writes its log to a file, not to stdout, so `kubectl logs`
shows nothing from the app itself. Ship a log agent as a NATIVE
sidecar so the log becomes visible.

Create pod `app-with-sidecar` in namespace `design`:

1. Main container `app`:
   - image: `busybox:1.36`
   - appends a line `$(date) request handled` to
     `/var/log/app/app.log` every 2 seconds
2. A native sidecar container `log-agent`:
   - image: `busybox:1.36`
   - declared under `initContainers` with `restartPolicy: Always`
     (this is what makes it a sidecar, not a regular init container)
   - runs `tail -F /var/log/app/app.log`
3. Both containers mount a shared `emptyDir` volume named `logs`
   at `/var/log/app`.

Constraints:
- `log-agent` must be a native sidecar (an initContainers entry with
  restartPolicy Always), NOT a second entry under `containers`.
- The volume must be an `emptyDir` named exactly `logs`.

## Acceptance criteria

- [ ] pod `app-with-sidecar` is Running in `design`
- [ ] `log-agent` sits under `initContainers` with restartPolicy `Always`
- [ ] both containers mount volume `logs` at `/var/log/app`
- [ ] volume `logs` is an emptyDir
- [ ] `kubectl logs app-with-sidecar -c log-agent` shows
      "request handled" lines

## Hints

<details><summary>Hint 1: where the YAML comes from</summary>
Docs search term: "Sidecar Containers". The page has a pod example
with an initContainers entry carrying restartPolicy: Always; copy it
and rename things. A regular two-containers pod will fail the grading
even though it also tails the log.
</details>

<details><summary>Hint 2: the one field that matters</summary>
A sidecar IS an init container plus restartPolicy: Always. That
single field changes its lifecycle: it starts before the main
container, keeps running alongside it, and does not block pod
completion. Without the field, tail -F would block the init phase
forever and the pod would never leave Init.
</details>
