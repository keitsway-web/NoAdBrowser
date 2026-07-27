/**
 * AdBlocker.js
 * Comprehensive Ad-Blocking & Popup/Popunder/Clickjacking Prevention for WKWebView.
 * iOS 14.3+ Compatible.
 */
(function() {
    'use strict';
    if (window.__noAdBlockerInjected) return;
    window.__noAdBlockerInjected = true;

    // 1. Prevent Unauthorized Window Open (Popups / Popunders)
    window.open = function(url, target, features) {
        console.log('[NoAdBrowser] Blocked window.open attempt to:', url);
        if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.popupBlocked) {
            window.webkit.messageHandlers.popupBlocked.postMessage({ url: url });
        }
        return null; // Prevent opening new popups/popunders
    };

    // 2. Prevent Sudden Unwanted Location Redirects on Click
    let lastUserClickTime = 0;
    document.addEventListener('click', function(e) {
        lastUserClickTime = Date.now();
    }, true);

    const originalLocationAssign = window.location.assign;
    window.location.assign = function(url) {
        if (Date.now() - lastUserClickTime > 3000) {
            console.log('[NoAdBrowser] Prevented non-user triggered location.assign:', url);
            return;
        }
        originalLocationAssign.call(window.location, url);
    };

    // 3. Remove Invisible Clickjacking Overlays
    function cleanClickjackOverlays() {
        const elements = document.querySelectorAll('div, a, span, iframe');
        elements.forEach(el => {
            const style = window.getComputedStyle(el);
            const isFixedOrAbsolute = style.position === 'fixed' || style.position === 'absolute';
            const isFullSize = el.offsetWidth >= window.innerWidth * 0.8 && el.offsetHeight >= window.innerHeight * 0.8;
            const isTransparent = parseFloat(style.opacity) < 0.1 || style.backgroundColor === 'rgba(0, 0, 0, 0)' || style.visibility === 'hidden';
            const highZIndex = parseInt(style.zIndex, 10) > 50;

            if (isFixedOrAbsolute && isFullSize && (isTransparent || highZIndex) && !el.querySelector('video')) {
                console.log('[NoAdBrowser] Removing clickjack overlay:', el);
                el.style.setProperty('pointer-events', 'none', 'important');
                el.style.setProperty('display', 'none', 'important');
            }
        });
    }

    // 4. Clean Common Ad Containers & Banners
    const adSelectors = [
        '[id*="popunder"]', '[class*="popunder"]',
        '[id*="ad-"]', '[class*="ad-"]',
        '[id*="banner"]', '[class*="banner"]',
        'iframe[src*="doubleclick"]', 'iframe[src*="ad"]',
        '.ad-overlay', '.popup-overlay', '.click-shield'
    ];

    function removeAdElements() {
        adSelectors.forEach(selector => {
            document.querySelectorAll(selector).forEach(el => {
                if (!el.querySelector('video')) {
                    el.remove();
                }
            });
        });
    }

    document.addEventListener('DOMContentLoaded', () => {
        cleanClickjackOverlays();
        removeAdElements();
    });

    const observer = new MutationObserver(() => {
        cleanClickjackOverlays();
        removeAdElements();
    });

    observer.observe(document.documentElement, {
        childList: true,
        subtree: true
    });

    setInterval(cleanClickjackOverlays, 1000);
})();
