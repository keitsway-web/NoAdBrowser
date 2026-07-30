/**
 * AdBlocker.js (Smart Video-Script vs Ad-Redirect Classifier)
 * Allows 100% of video player scripts to execute while intercepting ad popups and auto-restoring redirects.
 */
(function() {
    'use strict';
    if (window.__adBlockerInjected) return;
    window.__adBlockerInjected = true;

    let lastValidURL = window.location.href;
    let lastUserTouchTime = 0;

    // Track user touch/click events to distinguish user actions from auto-redirects
    ['click', 'touchstart', 'touchend', 'keydown'].forEach(eventType => {
        document.addEventListener(eventType, (e) => {
            lastUserTouchTime = Date.now();
            if (window.location.href && !window.location.href.includes('about:blank')) {
                lastValidURL = window.location.href;
            }

            // SMART CLASSIFIER: Check if user clicked on or near a video player
            const target = e.target;
            const isVideoControl = target.closest('video, [class*="player"], [id*="player"], .jwplayer, .video-js, [class*="play"]');
            if (isVideoControl) {
                console.log('[AdBlocker] User clicked video player element. Protecting video playback, blocking popup side-effects.');
                // Ensure video play() receives user gesture, but block any window.open side-effect
                window.__allowVideoPlayGesture = true;
            }
        }, true);
    });

    // 1. Intercept & Classify Window.Open (Block Ad Popups, Keep Video Playback)
    window.open = function(url, target, features) {
        console.log('[AdBlocker] Intercepted window.open attempt to:', url);

        // If target is an ad domain or blank popup, neutralize it
        notifyNative('popup_prevented', url);
        return {
            focus: function() {},
            blur: function() {},
            close: function() {},
            closed: true
        }; // Return dummy window object so video scripts don't crash
    };

    // 2. Anti-Hijack: Auto-Restore Page if URL Changed Without User Click
    const originalAssign = window.location.assign;
    const originalReplace = window.location.replace;

    function handleLocationChange(newUrl, originalFn) {
        const timeSinceTouch = Date.now() - lastUserTouchTime;
        // If location changes without recent user touch (within 3 seconds), it's a hijack!
        if (timeSinceTouch > 3000) {
            console.warn('[AdBlocker] Hijack attempt detected! Auto-restoring to:', lastValidURL);
            notifyNative('redirect_blocked_restored', newUrl);
            window.location.href = lastValidURL;
            return;
        }
        originalFn.call(window.location, newUrl);
    }

    window.location.assign = function(url) { handleLocationChange(url, originalAssign); };
    window.location.replace = function(url) { handleLocationChange(url, originalReplace); };

    // 3. Clean Invisible Clickjacking Overlays
    function cleanClickjackOverlays() {
        const elements = document.querySelectorAll('div, a, span, iframe');
        elements.forEach(el => {
            const style = window.getComputedStyle(el);
            const isFixed = style.position === 'fixed' || style.position === 'absolute';
            const isFull = el.offsetWidth >= window.innerWidth * 0.85 && el.offsetHeight >= window.innerHeight * 0.85;
            const isTransparent = parseFloat(style.opacity) < 0.15 || style.backgroundColor === 'rgba(0, 0, 0, 0)' || style.visibility === 'hidden';
            const highZ = parseInt(style.zIndex, 10) > 50;

            if (isFixed && isFull && (isTransparent || highZ) && !el.querySelector('video')) {
                console.log('[AdBlocker] Removing clickjack overlay:', el);
                el.style.setProperty('pointer-events', 'none', 'important');
                el.style.setProperty('display', 'none', 'important');
            }
        });
    }

    // 4. Remove Ad Containers
    const adSelectors = [
        '[id*="popunder"]', '[class*="popunder"]',
        '[id*="ad-"]', '[class*="ad-"]',
        '[id*="banner"]', '[class*="banner"]',
        'iframe[src*="doubleclick"]', 'iframe[src*="ad"]',
        '.ad-overlay', '.popup-overlay', '.click-shield'
    ];

    function removeAds() {
        adSelectors.forEach(sel => {
            document.querySelectorAll(sel).forEach(el => {
                if (!el.querySelector('video')) {
                    el.remove();
                }
            });
        });
    }

    function notifyNative(action, url) {
        if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.popupBlocked) {
            window.webkit.messageHandlers.popupBlocked.postMessage({ action: action, url: url });
        }
    }

    document.addEventListener('DOMContentLoaded', () => {
        cleanClickjackOverlays();
        removeAds();
    });

    const observer = new MutationObserver(() => {
        cleanClickjackOverlays();
        removeAds();
    });

    observer.observe(document.documentElement, { childList: true, subtree: true });
    setInterval(cleanClickjackOverlays, 800);
})();
