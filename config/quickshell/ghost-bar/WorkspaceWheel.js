// Deterministic cylindrical projection; the component owns input and animation.
function ring(workspaces, current) {
    var ids = [1, 2, 3, 4, 5];
    workspaces.forEach(function (w) {
        if (w.id > 5 && w.windows > 0 && ids.indexOf(w.id) < 0) ids.push(w.id);
    });
    // Show a manually opened higher empty desktop without adding a scroll target.
    if (current > 5 && ids.indexOf(current) < 0) ids.push(current);
    return ids.sort(function (a, b) { return a - b; });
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
// One drop of light between the dots. Water clings before it moves: the drop swells
// out of the dot it leaves, stretches into a waist and pinches off as it lands.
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
    var startX = positions[source];
    var endX = positions[target];
    var stretch = Math.sin(Math.PI * t);
    // Water is pulled out of the dot it leaves: the head swells into being over the
    // first third of the step rather than sliding out already full.
    var emerge = .42 + .58 * smoothstep(Math.min(1, t * 2.6));
    // The head is squeezed wider along the direction of travel as it pulls away.
    var ry = radius * emerge * (1 + .1 * stretch);
    result.head = {
        x: startX + (endX - startX) * t,
        rx: ry * (1 + .55 * stretch),
        ry: ry
    };
    // Surface tension holds the tail, then lets go late and all at once.
    var tailRadius = radius * Math.pow(1 - t, .65);
    if (tailRadius > .3) {
        result.tail = {x: startX, r: tailRadius};
        var gap = Math.min(1, Math.abs(result.head.x - startX) / (2 * radius));
        result.bridge = {
            x1: startX,
            x2: result.head.x,
            r1: tailRadius,
            r2: result.head.ry,
            // A full capsule when the dots touch, a pinched waist once they part.
            waist: Math.min(tailRadius, result.head.ry) * (1 - .72 * smoothstep(gap))
        };
    }
    return result;
}
if (typeof module !== 'undefined') module.exports = {ring, modulo, distance, project, pills, drop, smoothstep};
