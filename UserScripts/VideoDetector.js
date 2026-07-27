/**
 * VideoDetector.js
 * Scans web page for HTML5 videos, HLS (.m3u8) manifests, and direct MP4 URLs.
 * Sends detected video details to Swift layer.
 * iOS 14.3+ Compatible.
 */
(function() {
    'use strict';
    if (window.__videoDetectorInjected) return;
    window.__videoDetectorInjected = true;

    const detectedUrls = new Set();

    function notifyVideoFound(url, type, title) {
        if (!url || detectedUrls.has(url)) return;
        // Ignore blob: or data: URLs if not processable
        if (url.startsWith('blob:') || url.startsWith('data:')) return;

        detectedUrls.add(url);
        console.log('[NoAdBrowser] Video Detected:', type, url);

        if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.videoDetected) {
            window.webkit.messageHandlers.videoDetected.postMessage({
                url: url,
                type: type, // 'm3u8' or 'mp4'
                title: title || document.title || 'Video File'
            });
        }
    }

    function scanPageVideos() {
        // 1. Scan <video> and <source> tags
        const videos = document.querySelectorAll('video');
        videos.forEach(video => {
            const pageTitle = document.title;
            if (video.src) {
                const type = video.src.includes('.m3u8') ? 'm3u8' : 'mp4';
                notifyVideoFound(video.src, type, pageTitle);
            }
            video.querySelectorAll('source').forEach(source => {
                if (source.src) {
                    const type = source.src.includes('.m3u8') ? 'm3u8' : 'mp4';
                    notifyVideoFound(source.src, type, pageTitle);
                }
            });
        });

        // 2. Scan links ending with .m3u8 or .mp4
        const links = document.querySelectorAll('a[href*=".m3u8"], a[href*=".mp4"]');
        links.forEach(link => {
            const type = link.href.includes('.m3u8') ? 'm3u8' : 'mp4';
            notifyVideoFound(link.href, type, link.innerText || document.title);
        });
    }

    // 3. Hook XMLHttpRequest & Fetch to capture dynamically loaded .m3u8 playlists
    const originalOpen = XMLHttpRequest.prototype.open;
    XMLHttpRequest.prototype.open = function(method, url) {
        if (typeof url === 'string') {
            if (url.includes('.m3u8')) {
                notifyVideoFound(url, 'm3u8', document.title);
            } else if (url.includes('.mp4')) {
                notifyVideoFound(url, 'mp4', document.title);
            }
        }
        return originalOpen.apply(this, arguments);
    };

    const originalFetch = window.fetch;
    window.fetch = function(input, init) {
        const url = (typeof input === 'string') ? input : (input && input.url ? input.url : '');
        if (url.includes('.m3u8')) {
            notifyVideoFound(url, 'm3u8', document.title);
        } else if (url.includes('.mp4')) {
            notifyVideoFound(url, 'mp4', document.title);
        }
        return originalFetch.apply(this, arguments);
    };

    // Periodic & Mutation scan
    scanPageVideos();
    setInterval(scanPageVideos, 2000);
})();
