/**
 * Injected Video Detector Engine
 * Sniffs HTML5 video elements, HLS .m3u8 URLs, and MP4 links.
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
        console.log('[VideoDetector] Detected stream:', type, url);

        window.parent.postMessage({
            type: 'VIDEO_DETECTED',
            url: url,
            videoType: type,
            title: title || document.title || 'Video File'
        }, '*');
    }

    function scanPageVideos() {
        const videos = document.querySelectorAll('video');
        videos.forEach(video => {
            if (video.src) {
                const type = video.src.includes('.m3u8') ? 'm3u8' : 'mp4';
                notifyVideoFound(video.src, type, document.title);
            }
            video.querySelectorAll('source').forEach(source => {
                if (source.src) {
                    const type = source.src.includes('.m3u8') ? 'm3u8' : 'mp4';
                    notifyVideoFound(source.src, type, document.title);
                }
            });
        });

        const links = document.querySelectorAll('a[href*=".m3u8"], a[href*=".mp4"]');
        links.forEach(link => {
            const type = link.href.includes('.m3u8') ? 'm3u8' : 'mp4';
            notifyVideoFound(link.href, type, link.innerText || document.title);
        });
    }

    // Intercept XHR & Fetch for dynamically loaded .m3u8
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
    setInterval(scanPageVideos, 2000);
})();
