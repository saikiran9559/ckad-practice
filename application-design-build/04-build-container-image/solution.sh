#!/usr/bin/env bash
# Scenario 04 solution.
# Exam path:
#   cd /root/image-build && ls           # app.sh is the build context
#   write the Containerfile: FROM, COPY, CMD - three lines
#   podman build -t local/log-app:v1 .   # or docker build
#   podman images | grep log-app         # confirm the tag landed
#   podman save -o log-app-v1.tar local/log-app:v1
# The trap: CMD ["sh", "/app.sh"] (exec form) vs CMD sh /app.sh (shell
# form) both work here, but ENTRYPOINT + CMD confusion is the classic
# mistake; keep it to one CMD. Docs search term: "Dockerfile reference".
set -euo pipefail

if command -v podman >/dev/null 2>&1; then ENG=podman; else ENG=docker; fi

cd /root/image-build

cat > Containerfile <<'EOF'
FROM busybox:1.36
COPY app.sh /app.sh
CMD ["sh", "/app.sh"]
EOF

$ENG build -t local/log-app:v1 .

# save writes the image (layers + manifest.json) into one tar archive,
# the format kubectl/ctr/other hosts can import
$ENG save -o log-app-v1.tar local/log-app:v1

$ENG images | grep log-app
ls -l log-app-v1.tar
echo "done; run: bash lab.sh verify"
