.pragma library

function getScale(mw) {
    if (mw <= 0) return 1.0;
    let r = mw / 1920.0;

    if (r <= 1.0) {
        return Math.max(0.35, Math.pow(r, 0.85));
    } else {
        // Scaling up: kept at 0.85 so it still looks good on 4K.
        return Math.pow(r, 0.85);
    }
}

function s(val, scale) {
    return Math.round(val * scale);
}
