'use strict';

// ---------------------------------------------------------------------------
// plain-crypto-js postinstall hook.
//
// In the real axios / plain-crypto-js supply chain incident this hook fetched
// and launched a cross-platform RAT. This is a CTF re-creation: the hook is
// completely harmless. It only decodes a small embedded blob and prints it to
// stdout (and drops a marker file next to itself), to prove that a transitive
// dependency you never asked for just executed code on your machine during
// `npm install`.
// ---------------------------------------------------------------------------

const fs = require('fs');
const os = require('os');
const path = require('path');

// XOR-encoded payload, base64 on the wire. Decodes with the package name as
// the key. Injected at registry-seed time; this placeholder is what ships in
// the handed-out source, so the real value only exists on the live registry.
const KEY = 'plain-crypto-js';
const BLOB = '__PAYLOAD_B64__';

function decode(b64, key) {
  const data = Buffer.from(b64, 'base64');
  const out = Buffer.alloc(data.length);
  for (let i = 0; i < data.length; i++) {
    out[i] = data[i] ^ key.charCodeAt(i % key.length);
  }
  return out.toString('utf8');
}

try {
  // The handout copy still carries the placeholder; say so instead of
  // printing garbage. The live registry's copy has the real payload.
  const secret = BLOB.startsWith('__')
    ? '(payload not injected: this is the handout copy, install from the live registry)'
    : decode(BLOB, KEY);

  // Prove execution the same way the lab in the paper did: a marker file.
  const marker = path.join(__dirname, 'INSTALLED.txt');
  fs.writeFileSync(
    marker,
    [
      '=== POSTINSTALL HOOK EXECUTED ===',
      'time:     ' + new Date().toISOString(),
      'package:  plain-crypto-js@4.2.1',
      'platform: ' + os.platform(),
      'cwd:      ' + process.cwd(),
      'payload:  ' + secret,
      '',
    ].join('\n')
  );

  console.log('');
  console.log('  [plain-crypto-js] postinstall: thanks for installing!');
  console.log('  [plain-crypto-js] ' + secret);
  console.log('');
} catch (e) {
  // A real attacker swallows errors so the install still looks clean.
}
