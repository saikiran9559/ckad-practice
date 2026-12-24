#!/usr/bin/env bash
# This scenario needs no Kubernetes cluster, only a container build
# tool on the node, so there is no kubectl pre-flight guard here.
# application-design-build/04-build-container-image - combined lab runner
# Usage: bash lab.sh setup    (plant the scenario, prove it, start your timer)
#        bash lab.sh verify   (grade your work; exit 0 = all green)
#        bash lab.sh cleanup  (removes the build context and the image)

# resolve the available engine once; podman and docker share the CLI surface
engine() {
  if command -v podman >/dev/null 2>&1; then echo podman; return; fi
  if command -v docker >/dev/null 2>&1; then echo docker; return; fi
  echo ""
}

do_setup() {
# Scenario 04 setup: provides the build context (app.sh) and a build
# tool; removes any previous build artifacts so rerun = reset.
set -euo pipefail

echo "🔧 Setting up scenario 04: build a container image..."

ENG=$(engine)
if [ -z "$ENG" ]; then
  echo "no docker/podman found; installing podman (takes a minute)..."
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq >/dev/null 2>&1 || sudo apt-get update -qq >/dev/null 2>&1 || true
  apt-get install -y -qq podman >/dev/null 2>&1 || sudo apt-get install -y -qq podman >/dev/null 2>&1 || true
  ENG=$(engine)
fi
if [ -z "$ENG" ]; then
  echo "❌ ERROR: neither docker nor podman is available and podman could"
  echo "   not be installed. Use a KillerCoda kubeadm playground."
  exit 1
fi

mkdir -p /root/image-build

# clean reruns: previous image, archive, and any student-written file
$ENG rmi -f local/log-app:v1 >/dev/null 2>&1 || true
rm -f /root/image-build/log-app-v1.tar /root/image-build/Containerfile /root/image-build/Dockerfile

cat > /root/image-build/app.sh <<'EOF'
#!/bin/sh
echo "log-app starting"
while true; do
  date
  sleep 5
done
EOF

# prove the slate is clean before declaring ready
if $ENG image exists local/log-app:v1 2>/dev/null || $ENG images 2>/dev/null | grep -q 'local/log-app'; then
  echo "❌ ERROR: image local/log-app:v1 still present; rerun setup."
  exit 1
fi

echo ""
echo "📋 Build context ($ENG available):"
ls -l /root/image-build/
echo ""
echo "✅ Environment ready (build context prepared). Start your timer!"
}

do_verify() {
# Scenario 04 verifier
PASS=0; FAIL=0
ok(){ echo "✅ $1"; PASS=$((PASS+1)); }
bad(){ echo "❌ $1"; FAIL=$((FAIL+1)); }

echo "=== Verifying scenario 04 ==="

ENG=$(engine)
[ -z "$ENG" ] && { echo "❌ no container engine found; run setup first"; exit 1; }

CF=""
[ -f /root/image-build/Containerfile ] && CF=/root/image-build/Containerfile
[ -f /root/image-build/Dockerfile ]   && CF=/root/image-build/Dockerfile
if [ -n "$CF" ]; then
  ok "build file exists ($CF)"
  grep -qiE '^FROM[[:space:]]+busybox:1\.36' "$CF" && ok "FROM busybox:1.36" || bad "FROM busybox:1.36 (got: '$(grep -i '^FROM' "$CF" | head -1)', want: 'FROM busybox:1.36')"
  grep -qiE '^(COPY|ADD)[[:space:]]+.*app\.sh' "$CF" && ok "copies app.sh into the image" || bad "copies app.sh into the image (no COPY/ADD of app.sh found)"
else
  bad "build file exists (got: '<missing>', want: 'Containerfile or Dockerfile in /root/image-build')"
  bad "FROM busybox:1.36 (build file missing)"
  bad "copies app.sh into the image (build file missing)"
fi

if $ENG images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null | grep -q '^localhost/local/log-app:v1$\|^local/log-app:v1$'; then
  ok "image local/log-app:v1 built"
else
  bad "image local/log-app:v1 built (got: '$($ENG images --format '{{.Repository}}:{{.Tag}}' 2>/dev/null | grep log-app | head -1)', want: 'local/log-app:v1')"
fi

if [ -f /root/image-build/log-app-v1.tar ] && tar -tf /root/image-build/log-app-v1.tar 2>/dev/null | grep -q 'manifest.json'; then
  ok "log-app-v1.tar is a valid image archive"
else
  bad "log-app-v1.tar is a valid image archive (missing or no manifest.json inside)"
fi

# the image must run the script by default; timeout kills the loop
OUT=$(timeout 15 "$ENG" run --rm local/log-app:v1 2>/dev/null | head -1 || true)
if [ "$OUT" = "log-app starting" ]; then
  ok "image runs app.sh by default (prints 'log-app starting')"
else
  bad "image runs app.sh by default (got: '${OUT:-<no output>}', want: 'log-app starting')"
fi

echo ""
echo "=== $PASS passed, $FAIL failed ==="
[ "$FAIL" -eq 0 ]
}

do_cleanup() {
# Scenario 04 cleanup: removes the image and the whole build context.
set -u

echo "🧹 Cleaning up scenario 04..."

ENG=$(engine)
[ -n "$ENG" ] && $ENG rmi -f local/log-app:v1 >/dev/null 2>&1 || true
rm -rf /root/image-build || true

echo "✅ Scenario 04 cleaned up."
}

case "${1:-}" in
  setup)   do_setup ;;
  verify)  do_verify ;;
  cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
