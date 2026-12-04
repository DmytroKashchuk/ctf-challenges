'use strict';

// my-app: one dependency, one require. What could possibly go wrong?

const axios = require('axios');

console.log('my-app starting...');
console.log('axios version:', axios.VERSION || 'unknown');
console.log('Done.');
