// Shared m:ss formatting for the rail's now-playing readout and media popup.
function timecode(seconds) {
    const value = Math.max(0, seconds);
    return Math.floor(value / 60) + ":" + String(Math.floor(value % 60)).padStart(2, "0");
}

if (typeof module !== "undefined")
    module.exports = { timecode };
