# Supply Drop — Solution

## TL;DR
The private registry serves a poisoned `axios@1.14.1` whose `package.json` adds
a transitive dependency, `plain-crypto-js@4.2.1`. That package has a
`postinstall` lifecycle hook (`setup.js`) which decodes and reveals the flag.
`my-app` only ever declares `axios`, yet installing it runs `plain-crypto-js`'s
hook — the whole point of the challenge.

Flag: `TUCTF{a_s1ngl3_p0st1nst4ll_0wns_th3_wh0l3_tr33}`

## Intended path (what the registry teaches)
Point npm at the challenge registry and install the app in a scratch directory:

```bash
mkdir /tmp/victim && cd /tmp/victim
cat > package.json <<'EOF'
{ "name": "victim", "version": "1.0.0", "dependencies": { "axios": "^1.14.0" } }
EOF

npm install --registry https://supply-drop.tuctf.com --foreground-scripts
#   > plain-crypto-js@4.2.1 postinstall
#   [plain-crypto-js] TUCTF{...}
```

`--foreground-scripts` makes npm show the hook's stdout. Without it, npm hides
lifecycle-script output — but the hook also drops a marker file:

```bash
npm install --registry https://supply-drop.tuctf.com
cat node_modules/plain-crypto-js/INSTALLED.txt
```

Either way you never typed `plain-crypto-js`: it arrived transitively through
`axios`, and its install hook executed on your machine.

## Pure static path (no code execution)
You don't have to run the hook at all. Walk the registry like npm would and
decode the payload yourself. `solution/solve.py` does exactly this:

```bash
python3 solution/solve.py https://supply-drop.tuctf.com
```

It fetches `axios` metadata, notices the odd `plain-crypto-js` dependency,
downloads that tarball, pulls the base64 `BLOB` out of `setup.js`, and XORs it
with the key `plain-crypto-js`.

## Key takeaways (mirrors the research this is based on)
- The carrier package's **source was never modified** — only its
  `package.json` gained one dependency line.
- A dependency the app **never imports** still runs code at install time via a
  lifecycle hook.
- `npm install --ignore-scripts` would have stopped the hook from ever running
  (the package would sit on disk inert).
- Comparing `axios@1.14.0` (also on the registry, clean) with `axios@1.14.1`
  shows the single added line.
