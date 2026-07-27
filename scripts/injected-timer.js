/**
 * Injected Ad Timer Skip & Video Ad Acceleration
 */
(function() {
    'use strict';
    if (window.__timerSkipInjected) return;
    window.__timerSkipInjected = true;

    // 1. Video Ad Auto Skip
    function skipVideoAds() {
        const videos = document.querySelectorAll('video');
        videos.forEach(video => {
            const isShortAd = video.duration && video.duration <= 30 && video.duration > 0;
            const inAdContainer = video.closest('[class*="ad"], [id*="ad"], .video-ad, .preroll');

            if (isShortAd || inAdContainer) {
                if (!isNaN(video.duration) && video.currentTime < video.duration) {
                    console.log('[TimerSkip] Accelerating video ad');
                    video.currentTime = video.duration - 0.1;
                    video.playbackRate = 16.0;
                    video.muted = true;
                }
            }
        });
    }

    // 2. Auto Click Skip Buttons
    const skipKeywords = ['skip', 'スキップ', 'skip ad', '広告をスキップ', '閉じる', 'close ad'];

    function clickSkipButtons() {
        const elements = document.querySelectorAll('button, a, div[role="button"], span');
        elements.forEach(el => {
            const text = (el.innerText || el.textContent || '').trim().toLowerCase();
            if (skipKeywords.some(kw => text.includes(kw))) {
                const style = window.getComputedStyle(el);
                if (style.display !== 'none' && style.visibility !== 'hidden' && style.pointerEvents !== 'none') {
                    console.log('[TimerSkip] Clicking skip button:', text);
                    el.click();
                }
            }
        });
    }

    // 3. Shorten setTimeout Delay for Ad Countdowns
    const origSetTimeout = window.setTimeout;
    window.setTimeout = function(fn, delay, ...args) {
        if (typeof delay === 'number' && delay >= 2000 && delay <= 20000) {
            console.log('[TimerSkip] Shortening countdown delay from', delay, 'to 100ms');
            delay = 100;
        }
        return origSetTimeout(fn, delay, ...args);
    };

    setInterval(() => {
        skipVideoAds();
        clickSkipButtons();
    }, 500);
})();
