#!/bin/sh
#
# Runtime entrypoint for the Supply Drop registry.
#
# Verdaccio rewrites storage/.verdaccio-db.json on startup and refuses to start
# if it can't. Production runs with a read-only root filesystem, so the seeded
# storage baked into the image (/app/storage) is copied to a writable /tmp
# (emptyDir in k8s, tmpfs in docker-compose) on every boot. Each restart
# therefore starts from a pristine copy of the challenge packages.
set -eu

RUNTIME_STORAGE=/tmp/verdaccio-storage

rm -rf "$RUNTIME_STORAGE"
cp -R /app/storage "$RUNTIME_STORAGE"
# cp keeps the source file modes; make sure the runtime copy is writable no
# matter how the image layer's permissions ended up.
chmod -R u+w "$RUNTIME_STORAGE"

exec verdaccio --config /app/config.yaml
