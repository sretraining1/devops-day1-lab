const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');

test('home page contains release demo heading', () => {
  const html = fs.readFileSync('src/index.html', 'utf8');
  assert.match(html, /Release demo/);
});
