'use strict';

// Public API of plain-crypto-js. Harmless, and never actually imported by
// the carrier package that depends on it. The interesting part lives in the
// postinstall lifecycle hook (setup.js), not here.

const crypto = require('crypto');

function sha256(input) {
  return crypto.createHash('sha256').update(input).digest('hex');
}

function randomId(bytes = 16) {
  return crypto.randomBytes(bytes).toString('hex');
}

module.exports = { sha256, randomId };
