# Scenario 04: Build and export a container image

**Domain:** Application Design and Build | **Difficulty:** Medium | **Time:** ~12 min
**Requires:** docker or podman on the node (setup installs podman if neither is present)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (build context prepared). Start your timer!`

## Task

The team ships a tiny log app as a container image. Setup has placed
the application script at `/root/image-build/app.sh`. Working in
`/root/image-build/`:

1. Write a `Containerfile` (or `Dockerfile`) that:
   - uses base image `busybox:1.36`
   - copies `app.sh` to `/app.sh`
   - runs `sh /app.sh` as the default command
2. Build the image with the tag `local/log-app:v1`.
3. Export the built image to the archive
   `/root/image-build/log-app-v1.tar` (the OCI/docker save format).

Constraints:
- Do not modify `app.sh`.
- The image must run the script by default (no command override
  needed at run time).

## Acceptance criteria

- [ ] `/root/image-build/Containerfile` (or `Dockerfile`) exists,
      FROM busybox:1.36, copies app.sh
- [ ] image `local/log-app:v1` exists locally
- [ ] `/root/image-build/log-app-v1.tar` exists and is a valid image
      archive
- [ ] running the image prints `log-app starting`

## Hints

<details><summary>Hint 1: the build</summary>
cd /root/image-build, then `podman build -t local/log-app:v1 .`
(or `docker build ...`). podman reads a file named Containerfile or
Dockerfile automatically. Three instructions are enough: FROM, COPY,
CMD.
</details>

<details><summary>Hint 2: the export</summary>
`podman save -o log-app-v1.tar local/log-app:v1` (or
`docker save -o ...`). Check it with `tar -tf log-app-v1.tar`; a
valid archive lists a manifest.json.
</details>
