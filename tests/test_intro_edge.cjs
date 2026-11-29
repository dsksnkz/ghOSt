const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
function load(name) {
  const context = {};
  vm.createContext(context);
  vm.runInContext(fs.readFileSync('config/quickshell/ghost-bar/' + name + '.js', 'utf8'), context);
  return context;
}
const intro = load('IntroTopics');
assert.equal(intro.search('').length, 8);
assert.equal(intro.search('keybinds')[0].id, 'shortcuts');
assert.equal(intro.search('close window')[0].id, 'shortcuts');
assert.equal(intro.search('ethernet')[0].id, 'connections');
assert.equal(intro.search('microphone')[0].id, 'sound');
assert.equal(intro.search('zzzz missing').length, 0);
assert.equal(intro.topics.filter(t => t.recommended).length, 4);
console.log('PASS: Intro search');
