# Supply Drop

## Description
A self-contained npm registry (Verdaccio) that mirrors a few packages. One of
them, `axios@1.14.1`, has been tampered with: its `package.json` adds a
transitive dependency, `plain-crypto-js@4.2.1`, whose `postinstall` lifecycle
hook executes at install time and reveals the flag. The victim app `my-app`
declares only `axios` and never imports `plain-crypto-js`, yet installing it
runs the hook. This re-creates the mechanics of the real axios / plain-crypto-js
supply chain incident in a completely harmless way (the "payload" only prints a
string and writes a marker file).

**Author**: Dmytro Kashchuk
**Challenge Type**: Web (npm supply chain / postinstall lifecycle hook)
**Tester**: _TODO: someone other than the author must solve it and be named here before merge_

## Info
- Difficulty: Easy
- Flag: `TUCTF{a_s1ngl3_p0st1nst4ll_0wns_th3_wh0l3_tr33}`
- Shared Files: `dist/supply-drop.zip`: only the victim app (`my-app/`
  `package.json` + `index.js`) and a short spoiler-free README. The registry
  source is deliberately **not** handed out: noticing the extra dependency is
  the challenge, and the tarballs can be downloaded from the registry anyway.
- Connection Info: `https://supply-drop.tuctf.com` (an npm registry endpoint;
  opening it in a browser shows the Verdaccio package list)

## How players solve it
Point npm at the registry and install `axios` (or `my-app` from the handout) in
a scratch directory:
```bash
npm install axios --registry https://supply-drop.tuctf.com --foreground-scripts
# -> plain-crypto-js postinstall prints TUCTF{...}
```
Without `--foreground-scripts` npm hides the hook's output, but the install says
`added 2 packages` for a single dependency, and the hook leaves
`node_modules/plain-crypto-js/INSTALLED.txt` containing the flag.

Or without running anything, walk the metadata and decode the payload: see
`solution/solve.py` and `solution/README.md`.

## Running locally
```bash
docker compose up -d --build        # read-only rootfs + tmpfs /tmp, like prod
mkdir /tmp/victim && cd /tmp/victim
npm install axios --registry http://localhost:8000 --foreground-scripts
docker compose down
```
Reference solver: `python3 solution/solve.py http://localhost:8000`.

## How it's built
`challenge.yml` is the single source of truth for the flag. At image build
time, `challenge/seed.sh`:
1. reads the flag from `challenge.yml` (a `FLAG` env var overrides it; the
   build **fails** if neither yields a flag, so a fake flag can never ship
   silently) and XOR+base64-encodes it (key = `plain-crypto-js`) into
   `setup.js`,
2. starts a throwaway Verdaccio and publishes the packages into
   `/app/storage` (1.14.0 clean, then 1.14.1 poisoned, which becomes `latest`),
3. deletes its publisher credentials.

The loose package sources and `challenge.yml` are then removed from the image;
the only copy of the encoded flag is inside the published tarball. At runtime `entrypoint.sh` copies
`/app/storage` to `/tmp/verdaccio-storage` (Verdaccio rewrites its DB file on
startup and won't run on a read-only path) and starts Verdaccio with
registration, publishing and unpublishing disabled.

Production build is the standard one used by the CI (`.github/build-*.sh`), no
build-args needed:
```bash
docker build -t supply-drop .
```
To change the flag, edit it in `challenge.yml` only.

### Rebuilding the handout
`dist/supply-drop.zip` is built from `challenge/packages/my-app/` and
`challenge/handout/README.md`:
```bash
cd web/supply-drop
rm -rf /tmp/h && mkdir -p /tmp/h/my-app
cp challenge/packages/my-app/package.json challenge/packages/my-app/index.js \
   challenge/handout/README.md /tmp/h/my-app/
(cd /tmp/h && zip -r -q - my-app) > dist/supply-drop.zip
unzip -p dist/supply-drop.zip | grep -c -e a_s1ngl3 -e plain-crypto   # must print 0
```

## Hints/Information for Mods
Player-facing support hints, vague to specific:
- Hint 1 (vague): Point npm at the mirror and install `axios` (or the handout
  `my-app`) in a throwaway directory, then look at what actually landed in
  `node_modules`. The install is "chatty" for a reason.
- Hint 2: `my-app` only asks for `axios`, yet two packages are installed. Where
  did the second one come from, and what does its `package.json` run?
- Hint 3 (close to the answer): `plain-crypto-js` has a `postinstall` hook. Run
  the install with `npm install --foreground-scripts` to see its output, or read
  `node_modules/plain-crypto-js/INSTALLED.txt` after installing.

Operational notes:
- The intended "aha" is that a transitive dependency ran code during
  `npm install`. `--foreground-scripts` shows the hook's stdout; otherwise the
  flag is in `node_modules/plain-crypto-js/INSTALLED.txt`.
- `axios@1.14.0` (clean) is also on the registry, so players can diff the two
  `package.json` files and spot the single added dependency line.
- **Recent npm still runs the hook, but now warns about it.** On Node 24 / npm
  11.x a plain `npm install` prints
  `npm warn install-scripts ... plain-crypto-js@4.2.1 (postinstall: node setup.js)`
  and the hook *does* execute (the marker file and flag appear). The warning
  actually names the culprit, so it is a free hint rather than a blocker.
- Players whose client does not run dependency lifecycle scripts won't see
  anything happen on install: `npm` with `ignore-scripts=true`, **pnpm 10+**
  (it prints "Ignored build scripts: plain-crypto-js") and **bun** (blocks
  untrusted scripts by default). That is the defense from the research working
  as intended. Nudge them to look inside `node_modules/plain-crypto-js/setup.js`
  or to use plain `npm`.
- Nothing here contacts the public npm registry: uplinks and the `npm audit`
  proxy are disabled, so installs are fast and don't need egress.

## Infra Questionnaire (Unsure? Reach out to the Infrastructure team!)
- Does this challenge require Infra? **Y**: a long-running HTTP service
  (Verdaccio npm registry) on port `8000`.
- Does this challenge require a specific OS? **N**: image is `node:24-slim`.
- Does this challenge write to the filesystem? **Y**, only `/tmp`. The root
  filesystem can stay read-only, but **`/tmp` needs a writable `emptyDir`**
  (same as `origin-story`). Without it Verdaccio exits at startup.
- Does this challenge require a specific version of a language? **N**: Node 24
  LTS; Verdaccio pinned to `7.1.1` in the Dockerfile.
- Does this challenge require brute forcing? **N**
- Does this challenge have potential for RCE? **N**: Verdaccio only serves
  static packages; registration, publish and unpublish are disabled in
  `config.yaml` (verified: they return "user registration disabled" / 401).
  Players run install hooks on **their own** machines, never on the server.
- Specify any other requirements/Concerns here:
  - **Flag injection:** automatic, read from `challenge.yml` during
    `docker build .`. Players never receive the image, only the URL.
  - **Memory/CPU:** Verdaccio uses about 105 MiB RSS under light load, which
    fits the template's `200Mi` limit with little headroom. Suggested: limit
    `256Mi`, CPU `200m` is fine.
  - **Egress:** not required.
  - **TLS / tarball URLs:** Verdaccio builds the tarball URLs it advertises from
    the `Host` and `X-Forwarded-Proto` headers. Without `X-Forwarded-Proto:
    https` it emits `http://...` URLs, which then fail to download behind the
    TLS-terminating Gateway. Because this cluster fronts challenges with the
    Cilium Gateway (an HTTPRoute, not nginx) and we can't assume it forwards that
    header, the committed manifest `infra/challenges/supply-drop.yml` sets
    `VERDACCIO_PUBLIC_URL=https://supply-drop.tuctf.com` on the container, which
    pins the scheme and host regardless of proxy headers (verified: tarball URLs
    come out as `https://supply-drop.tuctf.com/...`).
  - **Replicas:** stateless for players (read-only serving). Any number of
    replicas is fine; no session affinity needed.
