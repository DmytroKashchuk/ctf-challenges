'use strict';

// Minimal stand-in for the axios entry point. The point of this challenge is
// the dependency metadata, not the HTTP client itself: the source below is
// untouched and harmless. Compare this package's package.json with the clean
// 1.14.0 release in the registry and notice the one line that was added.

const VERSION = '1.14.1';

function axios() {
  throw new Error('This is a CTF mirror of axios. Networking is not implemented.');
}

axios.VERSION = VERSION;
axios.create = () => axios;

module.exports = axios;
module.exports.default = axios;
