const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const context = vm.createContext({});
vm.runInContext(fs.readFileSync('config/quickshell/ghost-bar/ClipboardModel.js', 'utf8'), context);

const same = (a, b) => assert.equal(JSON.stringify(a), JSON.stringify(b));
const history = context.parseList([
    '12\thello world',
    'not-a-row',
    '13\tline  one   two',
    '14\t[[ binary data 244 KiB png 701x718 ]]',
    '15\tplain\ttext'
].join('\n'));
same(Array.from(history, e => e.id), ['12', '13', '14', '15']);
assert.equal(history[0].preview, 'hello world');
assert.equal(history[0].image, false);
assert.equal(history[2].image, true);
assert.equal(history[3].preview, 'plain\ttext');
assert.equal(context.label(history[0]), 'hello world');
assert.equal(context.label(history[1]), 'line one two');
assert.equal(context.label(history[2]), 'Image · 701×718 · 244 KiB');
assert.equal(context.label({preview:'   ', image:false}), '(empty)');

same(context.parsePins('{"bad":1}'), []);
same(context.parsePins('nope'), []);
const pins = context.parsePins(JSON.stringify([
    {key:'a', path:'/tmp/a', preview:'hello world', image:false},
    {key:'b', path:'/tmp/b', preview:'[[ binary data 1 KiB png 1x1 ]]', image:true},
    {bad:true}
]));
assert.equal(pins.length, 2);
assert.equal(pins[1].image, true);

const combined = context.combined(pins, history);
assert.equal(combined.length, 5);
assert.equal(combined[0].id, 'pin-a');
assert.equal(combined[0].pin, true);
assert.equal(combined[1].id, 'pin-b');
assert.equal(combined[2].id, '13');
assert.equal(combined.some(e => e.id === '12'), false);
assert.equal(context.visible(pins, history, true, '').length, 2);
assert.equal(context.visible(pins, history, false, 'IMAGE').length, 2);
assert.equal(context.visible(pins, history, false, 'plain').length, 1);
assert.equal(context.visible(pins, history, true, 'hello').length, 1);
assert.equal(context.visible(pins, history, false, 'zzz').length, 0);

same(context.copyCommand({id:'12', pin:false}), ['sh', '-c', 'cliphist decode "$1" | wl-copy', 'sh', '12']);
same(context.copyCommand({pin:true, path:'/tmp/pin file'}), ['sh', '-c', 'wl-copy < "$1"', 'sh', '/tmp/pin file']);
same(context.deleteCommand({id:'12', pin:false}), ['sh', '-c', 'printf "%s\\n" "$1" | cliphist delete', 'sh', '12']);
same(context.deleteCommand({pin:true, path:'/tmp/a'}), []);
same(context.pinCommand({id:'12'}, '/tmp/pins', '/tmp/pins/k'),
    ['sh', '-c', 'mkdir -p "$1" && cliphist decode "$2" > "$3"', 'sh', '/tmp/pins', '12', '/tmp/pins/k']);
same(context.removeCommand('/tmp/pins/k'), ['sh', '-c', 'rm -f "$1"', 'sh', '/tmp/pins/k']);
// Content never enters the shell script string as an argument value.
const command = context.pinCommand({id:'3$(touch /tmp/pwn)'}, '/tmp/pins', '/tmp/pins/x');
assert.equal(command[2].includes('pwn'), false);
assert.equal(command[5], '3$(touch /tmp/pwn)');
console.log('PASS: clipboard parsing, pin merging, search filtering and safe command builders');
