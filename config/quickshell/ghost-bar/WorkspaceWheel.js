// Deterministic cylindrical projection; the component owns input and animation.
function ring(workspaces, current) {
    // Five visible slots: once the desktop passes 5, slide the window forward
    // so 1 drops off the left and the current desktop stays at the right end.
    var end = Math.max(5, current || 1);
    var ids = [];
    for (var id = end - 4; id <= end; id++) ids.push(id);
    return ids;
}
function modulo(value, count) { return ((value % count) + count) % count; }
function distance(from, to, count, direction) {
    var delta = to - from;
    if (direction > 0) return modulo(delta, count);
    if (direction < 0) return -modulo(-delta, count);
    if (delta > count / 2) delta -= count;
    if (delta < -count / 2) delta += count;
    return delta;
}
function project(offset) {
    var a = Math.min(1.5, Math.abs(offset));
    var angle = a * Math.PI / 3;
    var depth = Math.cos(angle);
    // Settled label origins 0 / 38 / 76px: the centre digit sits between equal gaps.
    var radius = 38 / Math.sin(Math.PI / 3);
    return {
        x: 38 + (offset < 0 ? -1 : 1) * Math.sin(angle) * radius,
        // Scaled about the label's top edge; every digit keeps one centre line.
        y: 14 - 9 * (1 - (1 - depth) * (8 / 15)),
        scale: 1 - (1 - depth) * (8 / 15),
        rotation: -offset * Math.max(0, 1 - a) * 100,
        opacity: Math.max(0, Math.min(1, (1.45 - a) / .45)),
        depth: depth,
        ink: Math.round(184 + 71 * Math.max(0, depth * 2 - 1))
    };
}
// Pills: one fixed dot per desktop, centred on the rail slot the digits occupy.
function pills(count, pitch, centreX) {
    var positions = [];
    var centre = (count - 1) / 2;
    for (var i = 0; i < count; i++) positions.push(centreX + (i - centre) * pitch);
    return positions;
}
function smoothstep(t) {
    t = Math.max(0, Math.min(1, t));
    return t * t * (3 - 2 * t);
}
// The active light joins two neighbouring positions into one liquid bridge. The
// arriving lobe grows over the first half, both lobes fill the middle frame, then
// the departing lobe lets go.
function morph(progress, startX, endX, radius) {
    var t = Math.max(0, Math.min(1, progress));
    var targetRadius = radius * smoothstep(Math.min(1, t * 2));
    var sourceRadius = radius * (1 - smoothstep(Math.max(0, t * 2 - 1)));
    var result = {
        head: {x: endX, rx: targetRadius, ry: targetRadius},
        tail: null,
        bridge: null
    };
    if (sourceRadius > .3)
        result.tail = {x: startX, r: sourceRadius};
    if (sourceRadius > .3 && targetRadius > .3) {
        result.bridge = {
            x1: startX,
            x2: endX,
            r1: sourceRadius,
            r2: targetRadius,
            // Pinched waist between the two lobes, like the reference morph.
            waist: Math.min(sourceRadius, targetRadius) * .5
        };
    }
    return result;
}
// Direction only decides which dot is behind the other, so a step back mirrors a
// step forward exactly. The row does not wrap on screen, so a ring wrap becomes a
// leave-and-land instead of a slide across every dot.
function drop(position, count, pitch, centreX, radius, direction) {
    if (count < 1) return {nearest: 0, dots: [], head: null, tail: null, bridge: null, wrap: false};
    var positions = pills(count, pitch, centreX);
    var nearest = modulo(Math.round(position), count);
    var result = {
        nearest: nearest,
        dots: positions,
        head: {x: positions[nearest], rx: radius, ry: radius},
        tail: null,
        bridge: null,
        wrap: false
    };
    var from = Math.floor(position);
    var fraction = position - from;
    if (fraction < .0005) return result;
    var lower = modulo(from, count);
    var upper = modulo(from + 1, count);
    var back = direction < 0;
    var source = back ? upper : lower;
    var target = back ? lower : upper;
    // Progress along the step, whichever way it runs.
    var t = back ? 1 - fraction : fraction;
    if (lower + 1 !== upper) {
        result.wrap = true;
        var leaving = t < .5;
        var size = radius * smoothstep(leaving ? 1 - t * 2 : (t - .5) * 2);
        result.head = {x: positions[leaving ? source : target], rx: size, ry: size};
        return result;
    }
    var lobes = morph(t, positions[source], positions[target], radius);
    result.head = lobes.head;
    result.tail = lobes.tail;
    result.bridge = lobes.bridge;
    return result;
}
if (typeof module !== 'undefined') module.exports = {ring, modulo, distance, project, pills, drop, morph, smoothstep};
