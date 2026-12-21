// Invoked by osascript with data arguments, independent of the frontmost application.
function run(argv) {
    const [kind, target] = argv;
    const finder = Application("com.apple.finder");
    const normalizeName = s => s.normalize("NFKC").toLowerCase().replace(/[\s\p{P}]/gu, "");
    const normalizePath = s => s.normalize("NFC").replace(/\/+$/, "");
    function matches(w) {
        try {
            const url = w.target().url();
            if (!url || !url.startsWith("file://")) return false;
            const path = normalizePath(decodeURIComponent(url.slice(7)));
            if (kind === "path") return path === normalizePath(target);
            return normalizeName(path.split("/").pop()) === target || normalizeName(w.name()) === target;
        } catch (_) { return false; } // A virtual Finder view may have no local URL.
    }
    const windows = finder.finderWindows();
    const matching = windows.filter(matches);
    if (!matching.length) return "missing";
    if (matching.length !== 1) return "ambiguous";
    // A Finder window index can change when a tab is selected. Address its stable ID.
    const chosen = finder.finderWindows.byId(matching[0].id());
    if (!matches(chosen)) return "missing";
    chosen.close();
    return "closed";
}
