import QtQuick

// reads the icon's pixels once per picture the app sends and never per frame
Canvas {
    id: sampler

    required property Item image
    required property string source
    property bool active: true
    property var reading: null

    // One pass over the icon's solid pixels. Flat when under 2% stray more than a fifth of the
    // range from the commonest colour; otherwise the grey span it covers, a stray 2% trimmed each end.
    function read(data: var): var {
        const counts = {};
        const solid = [];
        for (let i = 0; i < data.length; i += 4) {
            if (data[i + 3] < 128)
                continue;
            const key = (data[i] >> 4) << 8 | (data[i + 1] >> 4) << 4 | data[i + 2] >> 4;
            counts[key] = (counts[key] ?? 0) + 1;
            solid.push(i);
        }
        if (solid.length === 0)
            return { glyph: true, low: 0, high: 1 };
        const top = Number(Object.keys(counts).reduce((a, b) => counts[a] >= counts[b] ? a : b));
        const ref = [(top >> 8) * 16 + 8, (top >> 4 & 15) * 16 + 8, (top & 15) * 16 + 8];
        const strays = solid.filter(i => [0, 1, 2].some(c => Math.abs(data[i + c] - ref[c]) > 51));
        if (strays.length < solid.length * 0.02)
            return { glyph: true, low: 0, high: 1 };
        // Desaturate's grey is the plain mean of the channels
        const greys = solid.map(i => (data[i] + data[i + 1] + data[i + 2]) / 765).sort((a, b) => a - b);
        const low = greys[Math.floor(greys.length * 0.02)], high = greys[Math.ceil(greys.length * 0.98) - 1];
        return high - low < 0.1 ? { glyph: false, low: 0, high: 1 } : { glyph: false, low: low, high: high };
    }

    visible: false
    renderStrategy: Canvas.Immediate
    readonly property string key: sampler.available && sampler.active
        && sampler.image.status === Image.Ready && sampler.width > 0 ? sampler.source : ""
    onKeyChanged: {
        if (sampler.key === "")
            return;
        sampler.loadImage(sampler.key);
        if (!sampler.isImageLoading(sampler.key))
            sampler.requestPaint();
    }
    onImageLoaded: sampler.requestPaint()
    onPaint: {
        const url = sampler.key;
        if (url === "" || sampler.isImageLoading(url))
            return;
        // a picture the canvas cannot read is tinted, as every icon was before
        let reading = { glyph: true, low: 0, high: 1 };
        if (sampler.isImageLoaded(url)) {
            const ctx = sampler.getContext("2d");
            ctx.clearRect(0, 0, sampler.width, sampler.height);
            ctx.drawImage(url, 0, 0, sampler.width, sampler.height);
            reading = sampler.read(ctx.getImageData(0, 0, sampler.width, sampler.height).data);
        }
        sampler.unloadImage(url);
        sampler.reading = reading;
    }
}
