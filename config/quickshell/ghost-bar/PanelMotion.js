// Media keeps a still window under the rail and slides only its content, so
// the compositor never repositions the surface mid-animation. Launcher and
// clipboard fade in place without directional motion.
var railGap = 54;

function duration(page, reducedMotion, standardDuration) {
    return reducedMotion ? 0 : page === "launcher" || page === "clipboard" ? 150 : standardDuration;
}

function topMargin(page, reveal, height) {
    if (page === "launcher" || page === "media" || page === "clipboard")
        return 0;
    return page === "calendar" ? 68 : railGap;
}

// Extra window height above the content for pages that slide inside the window.
function windowLead(page) {
    return page === "media" ? railGap : 0;
}

// Launcher content is 44px bar + 12px gap + four 48px rows and their gaps,
// plus the 32px frame padding. The window keeps this height while the content
// expands inside it: resizing a layer surface every frame makes the compositor
// stretch and jump the whole panel instead of animating smoothly.
var launcherHeight = 304;

function windowHeight(page, contentHeight) {
    return page === "launcher" ? launcherHeight : contentHeight;
}

// Fractional content offset inside the still window: hidden above at 0, resting at 1.
function slideOffset(page, reveal, height) {
    if (page !== "media")
        return 0;
    return -(height + railGap) * (1 - reveal);
}
