/**
 * VideoDetector.js (Enhanced Video Sniffer)
 * Deep scans for HTML5 videos, HLS (.m3u8), MP4 streams, Performance entries, and iFrames.
 */
(function() {
    'use strict';
    if (window.__videoDetectorInjected) return;
    window.__videoDetectorInjected = true;

    const detectedUrls = new Set();

    function notifyVideoFound(url, type, title) {
        if (!url || detectedUrls.has(url)) return;
        if (url.startsWith('blob:') || url.startsWith('data:')) return;

        detectedUrls.add(url);
        console.log('[VideoDetector] Stream sniffed:', type, url);

        if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.videoDetected) {
            window.webkit.messageHandlers.videoDetected.postMessage({
                url: url,
                type: type,
                title: title || document.title || 'Video Stream'
            });
        }
    }

    function scanPageVideos() {
        // 1. Scan <video> and <source> elements
        document.querySelectorAll('video').forEach(video => {
            if (video.src) {
                const type = video.src.includes('.m3u8') ? 'm3u8' : 'mp4';
                notifyVideoFound(video.src, type, document.title);
            }
            video.querySelectorAll('source').forEach(src => {
                if (src.src) {
                    const type = src.src.includes('.m3u8') ? 'm3u8' : 'mp4';
                    notifyVideoFound(src.src, type, document.title);
                }
            });
        });

        // 2. Scan links ending with .m3u8 or .mp4
        document.querySelectorAll('a[href*=".m3u8"], a[href*=".mp4"]').forEach(link => {
            const type = link.href.includes('.m3u8') ? 'm3u8' : 'mp4';
            notifyVideoFound(link.href, type, link.innerText || document.title);
        });

        // 3. Scan iFrames for embedded video players
        document.querySelectorAll('iframe').forEach(iframe => {
            try {
                if (iframe.src && (iframe.src.includes('.m3u8') || iframe.src.includes('.mp4'))) {
                    const type = iframe.src.includes('.m3u8') ? 'm3u8' : 'mp4';
                    notifyVideoFound(iframe.src, type, document.title);
                }
            } catch (e) {}
        });
    }

    // 4. Performance Observer to catch background HLS requests
    if (window.PerformanceObserver) {
        try {
            const observer = new PerformanceObserver((list) => {
                list.getEntries().forEach((entry) => {
                    if (entry.name) {
                        if (entry.name.includes('.m3u8')) notifyVideoFound(entry.name, 'm3u8', document.title);
                        else if (entry.name.includes('.mp4')) notifyVideoFound(entry.name, 'mp4', document.title);
                    }
                });
            });
            observer.observe({ entryTypes: ['resource'] });
        } catch (e) {}
    }

    // 5. Intercept XHR & Fetch
    const origOpen = XMLHttpRequest.prototype.open;
    XMLHttpRequest.prototype.open = function(method, url) {
        if (typeof url === 'string') {
            if (url.includes('.m3u8')) notifyVideoFound(url, 'm3u8', document.title);
            else if (url.includes('.mp4')) notifyVideoFound(url, 'mp4', document.title);
        }
        return origOpen.apply(this, arguments);
    };

    const origFetch = window.fetch;
    window.fetch = function(input, init) {
        const url = (typeof input === 'string') ? input : (input && input.url ? input.url : '');
        if (url.includes('.m3u8')) notifyVideoFound(url, 'm3u8', document.title);
        else if (url.includes('.mp4')) notifyVideoFound(url, 'mp4', document.title);
        return origFetch.apply(this, arguments);
    };

    scanPageVideos();
    setInterval(scanPageVideos, 1500);
})();
