# Scenario 05: Data that outlives the pod

**Domain:** Application Design and Build | **Difficulty:** Medium | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (default StorageClass confirmed). Start your timer!`

## Task

Prove to a skeptical teammate that a PersistentVolumeClaim keeps data
across pod restarts, unlike an emptyDir.

1. Create PVC `data-claim` in namespace `design`:
   - request: `100Mi`
   - accessModes: `ReadWriteOnce`
   - NO `storageClassName` field (let the default StorageClass serve it)
2. Create pod `data-writer` (image `busybox:1.36`) in `design` that
   mounts the claim at `/data` and runs:
   `sh -c 'echo "started $(date)" >> /data/log.txt; sleep 3600'`
3. Once the pod is Running, DELETE it and recreate it from the same
   manifest. `/data/log.txt` must now contain BOTH start lines: that
   is the proof the volume outlived the pod.

Constraints:
- Do not create a PV or StorageClass by hand; the default class
  provisions the volume.
- Keep the claim name, pod name, mount path, and command exactly as
  dictated.

## Acceptance criteria

- [ ] PVC `data-claim` is Bound, 100Mi, ReadWriteOnce
- [ ] pod `data-writer` is Running with the claim mounted at `/data`
- [ ] `/data/log.txt` holds 2 or more "started" lines (pod was
      deleted and recreated at least once)

## Hints

<details><summary>Hint 1: my PVC stays Pending</summary>
`kubectl describe pvc data-claim -n design`: if the event says
"waiting for first consumer", that is normal. The default class on
this playground uses WaitForFirstConsumer binding: the claim binds
only when a pod actually uses it. Create the pod and both go ready
together.
</details>

<details><summary>Hint 2: recreating the pod</summary>
Keep your pod manifest in a file (or dump it first:
`kubectl get pod data-writer -n design -o yaml > pod.yaml`). Then
`kubectl delete pod data-writer -n design` and apply the manifest
again. The command appends with `>>`, so the second start adds a
second line; count them with
`kubectl exec data-writer -n design -- wc -l /data/log.txt`.
</details>
