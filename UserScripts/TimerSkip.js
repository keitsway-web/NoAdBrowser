/**
 * TimerSkip.js
 * Automatically skips ad countdown timers, speeds up video ads, and auto-clicks skip buttons.
 * iOS 14.3+ Compatible.
 */
(function() {
    'use strict';
    if (window.__timerSkipInjected) return;
    window.__timerSkipInjected = true;

    // 1. Auto Skip Video Ads (Set currentTime to end if ad video)
    function skipVideoAds() {
        const videos = document.querySelectorAll('video');
        videos.forEach(video => {
            // Check if current video is a video ad (usually short duration or inside ad containers)
            const isShortAd = video.duration && video.duration <= 30 && video.duration > 0;
            const inAdContainer = video.closest('[class*="ad"], [id*="ad"], .video-ad, .preroll');
            
            if (isShortAd || inAdContainer) {
                if (!isNaN(video.duration) && video.currentTime < video.duration) {
                    console.log('[NoAdBrowser] Accelerating video ad to end');
                    video.currentTime = video.duration - 0.1;
                    video.playbackRate = 16.0; // Max speed
                    video.muted = true;
                }
            }
        });
    }

    // 2. Auto-click "Skip Ad", "スキップ", "Skip in X seconds" Buttons
    const skipButtonKeywords = [
        'skip', 'スキップ', 'skip ad', 'skip ad in', '広告をスキップ', '閉じる', 'close ad'
    ];

    function clickSkipButtons() {
        const buttons = document.querySelectorAll('button, a, div[role="button"], span');
        buttons.forEach(btn => {
            const text = (btn.innerText || btn.textContent || '').trim().toLowerCase();
            if (skipButtonKeywords.some(keyword => text.includes(keyword))) {
                const style = window.getComputedStyle(btn);
                if (style.display !== 'none' && style.visibility !== 'hidden' && style.pointerEvents !== 'none') {
                    console.log('[NoAdBrowser] Auto-clicking skip button:', text);
                    btn.click();
                }
            }
        });
    }

    // 3. Override Timer / Countdown Delay Functions
    // Optional: Speed up setInterval / setTimeout for timers
    const originalSetTimeout = window.setTimeout;
    window.setTimeout = function(fn, delay, ...args) {
        // If delay is typical ad countdown (3000ms - 15000ms), shorten it
        if (typeof delay === 'number' && delay >= 2000 && delay <= 20000) {
            console.log('[NoAdBrowser] Shortened timer from', delay, 'to 100ms');
            delay = 100;
        }
        return originalSetTimeout(fn, delay, ...args);
    };

    // Run loops
    setInterval(() => {
        skipVideoAds();
        clickSkipButtons();
    }, 500);
})();
