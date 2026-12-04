# Supply Drop — a self-contained npm registry (Verdaccio) that serves a
# poisoned "axios" whose transitive dependency runs a (harmless) postinstall
# hook carrying the flag.
#
# Build:  docker build -t supply-drop .
# The flag (from challenge.yml) is baked into the plain-crypto-js tarball at
# build time by seed.sh.

# Node 24 is the active LTS line (Node 20 reached end-of-life in April 2026).
FROM node:24-slim

# Pin Verdaccio to a known-good stable release.
RUN npm install -g verdaccio@7.1.1 \
    && npm cache clean --force

WORKDIR /app
COPY challenge/ /app/
# The flag is read from challenge.yml (single source of truth, also imported by
# CTFd). The CI runs a plain `docker build .` without build-args.
COPY challenge.yml /app/challenge.yml

# Seed the registry storage with the challenge packages, injecting the flag.
# Afterwards, drop everything that was only needed to build the storage
# (including challenge.yml, the loose package sources holding the encoded flag
# blob, and the build-time npm cache/logs). The flag then lives only inside the
# published tarball in ./storage, XOR-obfuscated.
RUN bash seed.sh \
    && rm -rf packages seed.sh config.seed.yaml htpasswd-seed challenge.yml \
              /tmp/verdaccio-seed.log /root/.npm \
    && chown -R node:node /app

USER node
EXPOSE 8000

# entrypoint.sh copies /app/storage to /tmp (the only writable path in prod,
# where the root filesystem is read-only) and starts Verdaccio on 0.0.0.0:8000
# with publishing and registration disabled.
CMD ["sh", "/app/entrypoint.sh"]
