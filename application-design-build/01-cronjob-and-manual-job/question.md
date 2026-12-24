# Scenario 01: CronJob plus a manual one-off run

**Domain:** Application Design and Build | **Difficulty:** Easy | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (namespace design is clean). Start your timer!`

## Task

The platform team wants a periodic log rotation task in namespace
`design`, plus a way to trigger it on demand.

1. Create a CronJob `log-rotator` in namespace `design`:
   - schedule: `*/2 * * * *`
   - image: `busybox:1.36`
   - command: `sh -c 'echo rotating logs at $(date)'`
   - concurrencyPolicy: `Forbid`
   - successfulJobsHistoryLimit: `3`
   - the job template's backoffLimit: `2`
   - restartPolicy: `OnFailure`

2. Trigger it once manually: create a Job named `log-rotator-manual`
   FROM the CronJob (do not write the Job spec by hand) and let it
   run to completion.

Constraints:
- The manual Job must be derived from the CronJob, not authored as a
  standalone manifest (its pod template must match the CronJob's).

## Acceptance criteria

- [ ] CronJob `log-rotator` exists in `design` with schedule `*/2 * * * *`
- [ ] concurrencyPolicy is `Forbid`, successfulJobsHistoryLimit is `3`
- [ ] jobTemplate backoffLimit is `2`, restartPolicy is `OnFailure`
- [ ] container image is `busybox:1.36`
- [ ] Job `log-rotator-manual` exists, was created manually (no
      ownerReferences), uses the same image, and has succeeded

## Hints

<details><summary>Hint 1: building the CronJob fast</summary>
`kubectl create cronjob -h` shows the imperative form that gets you
schedule, image, and command in one line. Fields it cannot set
(concurrencyPolicy, history limits, backoffLimit) go in via
`--dry-run=client -o yaml` plus an edit, or a patch afterwards.
Docs search term: "CronJob".
</details>

<details><summary>Hint 2: the manual run</summary>
You never write the manual Job by hand:
`kubectl create job log-rotator-manual --from=cronjob/log-rotator -n design`
copies the CronJob's pod template into a one-off Job.
</details>
