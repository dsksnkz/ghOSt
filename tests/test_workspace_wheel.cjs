const assert = require('node:assert/strict');
const geometry = require('../config/quickshell/ghost-bar/WorkspaceWheel.js');
assert.deepEqual(geometry.ring([],1), [1,2,3,4,5]);
assert.deepEqual(geometry.ring([],5), [1,2,3,4,5]);
assert.deepEqual(geometry.ring([],6), [2,3,4,5,6]);
assert.deepEqual(geometry.ring([{id:8,windows:1},{id:6,windows:0},{id:-4,windows:1}],7),[3,4,5,6,7]);
assert.deepEqual(geometry.ring([{id:8,windows:1}],8),[4,5,6,7,8]);
assert.equal(geometry.distance(4,0,5,0),1);
assert.equal(geometry.distance(0,4,5,0),-1);
assert.equal(geometry.distance(0,3,5,1),3);
assert.equal(geometry.distance(3,0,5,-1),-3);
assert.equal(geometry.modulo(-1,5),4);
for (const [offset,x,y,scale] of [[-1,0,14-9*11/15,11/15],[0,38,5,1],[1,76,14-9*11/15,11/15]]) {
    const actual=geometry.project(offset);
    assert.ok(Math.abs(actual.x-x)<1e-8);
    assert.ok(Math.abs(actual.y-y)<1e-8);
    assert.ok(Math.abs(actual.scale-scale)<1e-8);
    assert.equal(Math.abs(actual.rotation),0);
    assert.ok(Math.abs(actual.opacity-1)<1e-8);
}
for(let offset=-1.45;offset<=1.45;offset+=.01) {
    const actual=geometry.project(offset);
    assert.ok(actual.scale>0 && actual.scale<=1);
    assert.ok(actual.opacity>=0 && actual.opacity<=1);
}
assert.notEqual(geometry.project(.5).rotation,0);
assert.notEqual(geometry.project(.5).y,5);
// Pills: fixed dots around one centre; the drop travels between neighbours.
const dots=geometry.pills(5,20,49.5);
assert.equal(dots.length,5);
assert.ok(Math.abs(dots[2]-49.5)<1e-9);
assert.ok(Math.abs(dots[1]-dots[0]-20)<1e-9);
assert.ok(Math.abs(dots[4]-(49.5+2*20))<1e-9);
const settled=geometry.drop(2,5,20,49.5,6,1);
assert.equal(settled.nearest,2);
assert.equal(settled.tail,null);
assert.equal(settled.bridge,null);
assert.equal(settled.wrap,false);
assert.ok(Math.abs(settled.head.x-dots[2])<1e-9);
assert.ok(Math.abs(settled.head.rx-6)<1e-9&&Math.abs(settled.head.ry-6)<1e-9);
// Mid-step: both neighbouring dots are full white lobes joined by a pinched waist.
const half=geometry.drop(2.5,5,20,49.5,6,1);
assert.ok(Math.abs(half.head.x-dots[3])<1e-9);
assert.ok(Math.abs(half.head.rx-6)<1e-9&&Math.abs(half.head.ry-6)<1e-9);
assert.ok(half.tail&&Math.abs(half.tail.x-dots[2])<1e-9&&Math.abs(half.tail.r-6)<1e-9);
assert.ok(half.bridge&&Math.abs(half.bridge.waist-3)<1e-9);
assert.ok(half.bridge.waist<half.tail.r&&half.bridge.waist<half.head.ry);
// The arriving lobe grows first; the departing lobe is released after the midpoint.
const quarter=geometry.drop(2.25,5,20,49.5,6,1);
const late=geometry.drop(2.75,5,20,49.5,6,1);
assert.ok(quarter.head.rx<6&&quarter.tail.r>5.9);
assert.ok(late.head.rx>5.9&&late.tail.r<4);
// A step back is the exact mirror of a step forward.
for(const t of [.05,.2,.5,.75,.95]) {
    const forward=geometry.drop(2+t,5,20,49.5,6,1);
    const back=geometry.drop(3-t,5,20,49.5,6,-1);
    assert.ok(Math.abs((forward.head.x-59.5)+(back.head.x-59.5))<1e-9);
    assert.ok(Math.abs(forward.head.rx-back.head.rx)<1e-9&&Math.abs(forward.head.ry-back.head.ry)<1e-9);
    assert.ok((forward.tail===null)===(back.tail===null));
    if(forward.tail) {
        assert.ok(Math.abs((forward.tail.x-59.5)+(back.tail.x-59.5))<1e-9);
        assert.ok(Math.abs(forward.tail.r-back.tail.r)<1e-9);
    }
    if(forward.bridge) {
        assert.ok(Math.abs(forward.bridge.waist-back.bridge.waist)<1e-9);
    } else {
        assert.equal(back.bridge,null);
    }
}
// The drop lands whole and pinches off completely.
const landing=geometry.drop(2.999,5,20,49.5,6,1);
assert.ok(landing.tail===null||landing.bridge===null);
assert.ok(landing.head.rx<6.02&&landing.head.ry<6.02);
assert.ok(landing.head.rx>5.9);
// A ring wrap leaves the last dot and lands on the first; it never crosses the row.
const wrapOut=geometry.drop(4.25,5,20,49.5,6,1);
assert.equal(wrapOut.wrap,true);
assert.ok(Math.abs(wrapOut.head.x-dots[4])<1e-9&&wrapOut.head.rx<6);
const wrapIn=geometry.drop(4.75,5,20,49.5,6,1);
assert.ok(Math.abs(wrapIn.head.x-dots[0])<1e-9&&wrapIn.head.rx>0&&wrapIn.head.rx<6);
assert.equal(geometry.drop(4.5,5,20,49.5,6,1).head.rx,0);
assert.deepEqual(geometry.drop(4.75,5,20,49.5,6,-1).head.x,geometry.drop(4.75,5,20,49.5,6,1).head.x);
assert.deepEqual(geometry.drop(1,0,20,49.5,6,1),{nearest:0,dots:[],head:null,tail:null,bridge:null,wrap:false});
console.log('PASS: workspace eligibility, directed wraparound, measured settled positions, bounded cylindrical projection and mirrored drop geometry');
