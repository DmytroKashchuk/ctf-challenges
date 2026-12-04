#!/usr/bin/env python3
"""
Reference solver for "Supply Drop".

Pure static solve: it talks to the challenge registry over HTTP, walks the
dependency metadata the way npm would, downloads the offending tarball, and
XOR-decodes the postinstall payload WITHOUT executing anything. Safe to run
anywhere.

Usage:
    python3 solve.py [registry_url]
    # default: https://supply-drop.tuctf.com
"""
import io
import json
import sys
import tarfile
import urllib.request

REGISTRY = (sys.argv[1] if len(sys.argv) > 1 else "https://supply-drop.tuctf.com").rstrip("/")
KEY = b"plain-crypto-js"


def get_json(path):
    with urllib.request.urlopen(f"{REGISTRY}{path}", timeout=30) as r:
        return json.load(r)


def get_bytes(url):
    with urllib.request.urlopen(url, timeout=30) as r:
        return r.read()


def xor_decode(b64_blob):
    import base64
    data = base64.b64decode(b64_blob)
    return bytes(b ^ KEY[i % len(KEY)] for i, b in enumerate(data)).decode("utf-8", "replace")


def main():
    # 1. my-app depends on axios. Resolve what 'latest' axios actually is.
    axios = get_json("/axios")
    latest = axios["dist-tags"]["latest"]
    meta = axios["versions"][latest]
    print(f"[*] axios latest = {latest}")
    print(f"[*] axios dependencies = {meta.get('dependencies', {})}")

    # 2. The transitive dependency nobody asked for.
    deps = meta.get("dependencies", {})
    if "plain-crypto-js" not in deps:
        print("[!] expected a transitive dependency on plain-crypto-js")
        sys.exit(1)
    pcj_ver = deps["plain-crypto-js"]
    print(f"[*] transitive dependency: plain-crypto-js@{pcj_ver}")

    # 3. Download its tarball and read the postinstall script (no execution).
    pcj = get_json("/plain-crypto-js")
    # resolve exact version (here it's an exact pin, but be forgiving)
    ver = pcj_ver if pcj_ver in pcj["versions"] else pcj["dist-tags"]["latest"]
    tarball_url = pcj["versions"][ver]["dist"]["tarball"]
    print(f"[*] fetching {tarball_url}")
    raw = get_bytes(tarball_url)

    setup = None
    with tarfile.open(fileobj=io.BytesIO(raw), mode="r:gz") as tf:
        for m in tf.getmembers():
            if m.name.endswith("setup.js"):
                setup = tf.extractfile(m).read().decode("utf-8", "replace")
                break
    if setup is None:
        print("[!] no setup.js in the package")
        sys.exit(1)

    # 4. Pull the BLOB out of the postinstall and decode it.
    import re
    m = re.search(r"const BLOB = '([A-Za-z0-9+/=]+)'", setup)
    if not m:
        print("[!] could not find the payload blob")
        sys.exit(1)
    flag = xor_decode(m.group(1))
    print(f"\n[+] FLAG: {flag}")


if __name__ == "__main__":
    main()
