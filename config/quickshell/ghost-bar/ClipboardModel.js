// Pure clipboard transforms and command builders for the clipboard panel.
// Storage stays cliphist; pinned copies live as files under the state dir.

function isImagePreview(text) {
    return /^\[\[\s*binary data\b/.test(String(text || ""));
}

function parseLine(line) {
    const tab = line.indexOf("\t");
    if (tab <= 0)
        return null;
    const id = line.slice(0, tab);
    if (!/^\d+$/.test(id))
        return null;
    const preview = line.slice(tab + 1);
    return { id: id, preview: preview, image: isImagePreview(preview), pin: false };
}

function parseList(text) {
    const entries = [];
    for (const line of String(text || "").split(/\r?\n/)) {
        if (!line)
            continue;
        const entry = parseLine(line);
        if (entry)
            entries.push(entry);
    }
    return entries;
}

function imageLabel(preview) {
    const match = /^\[\[\s*binary data\s+(.+?)\s+(\w+)\s+(\d+)x(\d+)\s*\]\]$/.exec(preview);
    if (!match)
        return "Image";
    return "Image · " + match[3] + "×" + match[4] + " · " + match[1];
}

function label(entry) {
    if (!entry)
        return "";
    if (entry.image)
        return imageLabel(entry.preview);
    const text = String(entry.preview || "").replace(/\s+/g, " ").trim();
    return text || "(empty)";
}

function parsePins(text) {
    try {
        const parsed = JSON.parse(text);
        if (!Array.isArray(parsed))
            return [];
        return parsed.filter(pin => pin && typeof pin.key === "string" && typeof pin.path === "string"
            && typeof pin.preview === "string").map(pin => ({
                key: pin.key,
                path: pin.path,
                preview: pin.preview,
                image: !!pin.image
            }));
    } catch (_) {
        return [];
    }
}

function sameContent(a, b) {
    return !!a && !!b && !!a.image === !!b.image && a.preview === b.preview;
}

function pinRecord(pin) {
    return {
        id: "pin-" + pin.key,
        pin: true,
        key: pin.key,
        path: pin.path,
        preview: pin.preview,
        image: !!pin.image
    };
}

function combined(pins, history) {
    const entries = (pins || []).map(pinRecord);
    const seen = new Set(entries.map(entry => (entry.image ? "image\0" : "text\0") + entry.preview));
    for (const item of history || []) {
        const key = (item.image ? "image\0" : "text\0") + item.preview;
        if (seen.has(key))
            continue;
        seen.add(key);
        entries.push({
            id: String(item.id),
            pin: false,
            preview: item.preview,
            image: !!item.image
        });
    }
    return entries;
}

function visible(pins, history, pinsView, query) {
    const source = pinsView ? (pins || []).map(pinRecord) : combined(pins, history);
    const needle = String(query || "").trim().toLowerCase();
    if (!needle)
        return source;
    return source.filter(entry => label(entry).toLowerCase().includes(needle));
}

function copyCommand(entry) {
    if (!entry)
        return [];
    if (entry.pin)
        return ["sh", "-c", 'wl-copy < "$1"', "sh", entry.path];
    return ["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", String(entry.id)];
}

function deleteCommand(entry) {
    if (!entry || entry.pin)
        return [];
    return ["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete', "sh", String(entry.id)];
}

function pinCommand(entry, directory, path) {
    if (!entry)
        return [];
    return ["sh", "-c", 'mkdir -p "$1" && cliphist decode "$2" > "$3"', "sh",
        String(directory), String(entry.id), String(path)];
}

function removeCommand(path) {
    return ["sh", "-c", 'rm -f "$1"', "sh", String(path)];
}
