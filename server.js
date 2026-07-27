const express = require('express');
const axios = require('axios');
const path = require('path');
const fs = require('fs');

const app = express();
const PORT = process.env.PORT || 3000;

app.use(express.json());
app.use(express.static(path.join(__dirname, 'public')));
app.use('/scripts', express.static(path.join(__dirname, 'scripts')));

// Load Injected Scripts into memory
const adBlockScript = fs.readFileSync(path.join(__dirname, 'scripts', 'injected-adblock.js'), 'utf8');
const timerSkipScript = fs.readFileSync(path.join(__dirname, 'scripts', 'injected-timer.js'), 'utf8');
const videoDetectorScript = fs.readFileSync(path.join(__dirname, 'scripts', 'injected-videodetector.js'), 'utf8');

// MARK: - 1. Safe Proxy Endpoint with Script Injection
app.get('/proxy', async (req, res) => {
    const targetUrl = req.query.url;
    const adblock = req.query.adblock !== 'false';

    if (!targetUrl) {
        return res.status(400).send('URL query parameter is required.');
    }

    try {
        const response = await axios.get(targetUrl, {
            headers: {
                'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 14_3 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/14.0.2 Mobile/15E148 Safari/604.1'
            },
            responseType: 'text'
        });

        let html = response.data;
        const injectedJS = `
            <script>
                ${adblock ? adBlockScript : ''}
                ${adblock ? timerSkipScript : ''}
                ${videoDetectorScript}
            </script>
        `;

        // Inject scripts before </head> or <body>
        if (html.includes('</head>')) {
            html = html.replace('</head>', `${injectedJS}</head>`);
        } else if (html.includes('<body>')) {
            html = html.replace('<body>', `<body>${injectedJS}`);
        } else {
            html = injectedJS + html;
        }

        res.set('Content-Type', 'text/html');
        res.send(html);
    } catch (err) {
        console.error('Proxy Error:', err.message);
        res.status(500).send(`Proxy failed to fetch target page: ${err.message}`);
    }
});

// MARK: - 2. HLS Manifest Resolution Parser API
app.get('/api/parse-hls', async (req, res) => {
    const m3u8Url = req.query.url;
    if (!m3u8Url) return res.status(400).json({ error: 'url parameter required' });

    try {
        const response = await axios.get(m3u8Url);
        const content = response.data;

        if (typeof content !== 'string') {
            return res.json({ resolutions: [{ resolutionName: 'Default Stream', url: m3u8Url }] });
        }

        const lines = content.split(/\r?\n/);
        const resolutions = [];
        let currentWidth = 0, currentHeight = 0, currentBandwidth = 0;

        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line.startsWith('#EXT-X-STREAM-INF:')) {
                const bwMatch = line.match(/BANDWIDTH=(\d+)/);
                if (bwMatch) currentBandwidth = parseInt(bwMatch[1], 10);

                const resMatch = line.match(/RESOLUTION=(\d+)x(\d+)/);
                if (resMatch) {
                    currentWidth = parseInt(resMatch[1], 10);
                    currentHeight = parseInt(resMatch[2], 10);
                }
            } else if (!line.startsWith('#') && line.length > 0) {
                let streamUrl = line;
                if (!streamUrl.startsWith('http://') && !streamUrl.startsWith('https://')) {
                    streamUrl = new URL(line, m3u8Url).href;
                }

                let label = 'Auto / Best';
                if (currentHeight >= 1080) label = '1080p (FHD)';
                else if (currentHeight >= 720) label = '720p (HD)';
                else if (currentHeight >= 480) label = '480p (SD)';
                else if (currentHeight >= 360) label = '360p';
                else if (currentHeight > 0) label = `${currentHeight}p`;
                else if (currentBandwidth > 0) label = `${(currentBandwidth / 1000000).toFixed(1)} Mbps`;

                resolutions.push({
                    resolutionName: label,
                    width: currentWidth,
                    height: currentHeight,
                    bandwidth: currentBandwidth,
                    url: streamUrl
                });

                currentWidth = 0; currentHeight = 0; currentBandwidth = 0;
            }
        }

        if (resolutions.length === 0) {
            resolutions.push({ resolutionName: 'Standard Quality', width: 0, height: 0, bandwidth: 0, url: m3u8Url });
        }

        resolutions.sort((a, b) => b.height - a.height || b.bandwidth - a.bandwidth);
        res.json({ resolutions });
    } catch (err) {
        console.error('HLS Parser Error:', err.message);
        res.json({ resolutions: [{ resolutionName: 'Standard Quality', url: m3u8Url }] });
    }
});

// MARK: - 3. Video Download & Stream Combiner API
app.get('/api/download-mp4', async (req, res) => {
    const videoUrl = req.query.url;
    const title = req.query.title || 'video';

    if (!videoUrl) return res.status(400).send('url parameter required');

    const cleanTitle = title.replace(/[^a-zA-Z0-9_\-\u3040-\u30FF\u4E00-\u9FFF]/g, '_').substring(0, 40);
    const filename = `${cleanTitle}.mp4`;

    res.setHeader('Content-Disposition', `attachment; filename="${encodeURIComponent(filename)}"`);
    res.setHeader('Content-Type', 'video/mp4');

    if (videoUrl.includes('.m3u8')) {
        // Fetch media segment playlist
        try {
            const playlistRes = await axios.get(videoUrl);
            const content = playlistRes.data;
            const lines = content.split(/\r?\n/);
            const segmentUrls = [];

            for (const line of lines) {
                const trimmed = line.trim();
                if (!trimmed.startsWith('#') && trimmed.length > 0) {
                    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
                        segmentUrls.push(trimmed);
                    } else {
                        segmentUrls.push(new URL(trimmed, videoUrl).href);
                    }
                }
            }

            // Stream segments to client MP4 response sequentially
            for (const segUrl of segmentUrls) {
                try {
                    const segRes = await axios.get(segUrl, { responseType: 'arraybuffer' });
                    res.write(Buffer.from(segRes.data));
                } catch (e) {
                    console.error('Segment download failed:', segUrl, e.message);
                }
            }
            res.end();
        } catch (err) {
            console.error('HLS Download Error:', err.message);
            res.status(500).send('Failed to process video stream');
        }
    } else {
        // Direct MP4 Download Stream
        try {
            const response = await axios.get(videoUrl, { responseType: 'stream' });
            response.data.pipe(res);
        } catch (err) {
            console.error('Direct MP4 Download Error:', err.message);
            res.status(500).send('Failed to download MP4 file');
        }
    }
});

app.listen(PORT, () => {
    console.log(`===================================================`);
    console.log(`🚀 NoAdBrowser PWA App is running on port ${PORT}`);
    console.log(`📱 iPhone/iPad Safari Access URL: http://<Your-PC-IP>:${PORT}`);
    console.log(`===================================================`);
});
