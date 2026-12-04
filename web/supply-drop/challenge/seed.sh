#!/usr/bin/env bash
#
# Seed the Verdaccio storage with the challenge packages.
#
# Run at image BUILD time: it starts a throwaway Verdaccio (anonymous publish,
# loopback only), injects the real flag into the plain-crypto-js postinstall
# payload, publishes every package into ./storage, then shuts Verdaccio down.
# At runtime the registry serves ./storage read-only (see config.yaml).
#
# Usage: FLAG='TUCTF{...}' ./seed.sh
set -euo pipefail

cd "$(dirname "$0")"

# The flag comes from challenge.yml (the same file CTFd imports), so the flag
# served by the registry and the flag CTFd accepts can never drift apart. The
# CI builds with a plain `docker build .`, without build-args. A FLAG env var,
# if set, takes precedence (handy for testing).
# Note: do NOT write this as ${FLAG:-TUCTF{...}}: a brace-containing default
# breaks bash parameter expansion (it ends at the first '}') and appends a
# stray '}' to the flag.
if [ -z "${FLAG:-}" ]; then
  for yml in ./challenge.yml ../challenge.yml; do
    [ -f "$yml" ] || continue
    FLAG="$(YML="$yml" node -e '
      const s = require("fs").readFileSync(process.env.YML, "utf8");
      const m = s.match(/^flags:[ \t]*\r?\n[ \t]*-[ \t]*(.+?)[ \t]*\r?$/m);
      if (m) process.stdout.write(m[1].replace(/^(["\x27])(.*)\1$/, "$2"));
    ')"
    [ -n "$FLAG" ] && echo "[seed] flag read from $yml" && break
  done
fi
if [ -z "${FLAG:-}" ]; then
  echo "[seed] ERROR: no flag (set FLAG or provide challenge.yml with a flags: entry)" >&2
  exit 1
fi
KEY='plain-crypto-js'
SEED_REGISTRY='http://127.0.0.1:4873'

echo "[seed] encoding flag into plain-crypto-js payload"
PAYLOAD="$(FLAG="$FLAG" KEY="$KEY" node -e '
  const flag = Buffer.from(process.env.FLAG, "utf8");
  const key = process.env.KEY;
  const out = Buffer.alloc(flag.length);
  for (let i = 0; i < flag.length; i++) out[i] = flag[i] ^ key.charCodeAt(i % key.length);
  process.stdout.write(out.toString("base64"));
')"

# Inject the encoded payload into setup.js (in place; build context is throwaway).
PAYLOAD="$PAYLOAD" node -e '
  const fs = require("fs");
  const p = "packages/plain-crypto-js/setup.js";
  let s = fs.readFileSync(p, "utf8");
  s = s.replace("__PAYLOAD_B64__", process.env.PAYLOAD);
  fs.writeFileSync(p, s);
'

echo "[seed] starting throwaway Verdaccio for publishing"
verdaccio --config config.seed.yaml >/tmp/verdaccio-seed.log 2>&1 &
VERD_PID=$!

cleanup() { kill "$VERD_PID" >/dev/null 2>&1 || true; }
trap cleanup EXIT

# Wait for Verdaccio to accept connections (node-based, no curl dependency).
if ! SEED_REGISTRY="$SEED_REGISTRY" node -e '
  const http = require("http");
  const url = process.env.SEED_REGISTRY + "/-/ping";
  let tries = 0;
  (function ping() {
    http.get(url, (res) => { res.resume(); process.exit(res.statusCode === 200 ? 0 : retry()); })
        .on("error", retry);
    function retry() { if (++tries > 120) process.exit(1); setTimeout(ping, 500); return 0; }
  })();
'; then
  echo "[seed] Verdaccio did not start" >&2; cat /tmp/verdaccio-seed.log >&2; exit 1
fi
echo "[seed] Verdaccio is up"

# Register a throwaway publisher account and grab a real auth token (node, no curl).
echo "[seed] registering throwaway publisher account"
TOKEN="$(SEED_REGISTRY="$SEED_REGISTRY" node -e '
  const http = require("http");
  const u = new URL(process.env.SEED_REGISTRY + "/-/user/org.couchdb.user:seeder");
  const body = JSON.stringify({ name: "seeder", password: "pw-" + Math.random().toString(36).slice(2) });
  const req = http.request(u, { method: "PUT", headers: { "Content-Type": "application/json", "Content-Length": Buffer.byteLength(body) } }, (res) => {
    let s = ""; res.on("data", (d) => s += d); res.on("end", () => {
      try { process.stdout.write(JSON.parse(s).token || ""); } catch (e) {}
    });
  });
  req.on("error", () => {});
  req.end(body);
')"

if [ -z "$TOKEN" ]; then
  echo "[seed] failed to obtain auth token" >&2
  cat /tmp/verdaccio-seed.log >&2 || true
  exit 1
fi

NPMRC="$(mktemp)"
{
  echo "registry=$SEED_REGISTRY"
  echo "//127.0.0.1:4873/:_authToken=$TOKEN"
} > "$NPMRC"
export npm_config_userconfig="$NPMRC"

publish() {
  local dir="$1"
  echo "[seed] publishing $dir"
  ( cd "packages/$dir" && npm publish --registry "$SEED_REGISTRY" )
}

# Order matters: publish 1.14.0 before 1.14.1 so that 1.14.1 ends up as 'latest'.
publish plain-crypto-js
publish axios-clean      # axios@1.14.0, clean
publish axios            # axios@1.14.1, poisoned -> becomes 'latest'

# Remove the throwaway publisher credentials so they never ship in the image.
rm -f htpasswd-seed "$NPMRC"

echo "[seed] done; packages are in ./storage"
