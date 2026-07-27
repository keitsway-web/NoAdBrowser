/**
 * Injected AdBlocker & Popunder / Overlay Prevention
 */
(function() {
    'use strict';
    if (window.__adBlockerInjected) return;
    window.__adBlockerInjected = true;

    // 1. Prevent Popup / Popunder (window.open)
    window.open = function(url, target, features) {
        console.log('[AdBlocker] Prevented window.open:', url);
        window.parent.postMessage({ type: 'ADBLOCK_EVENT', action: 'popup_prevented', url: url }, '*');
        return null;
    };

    // 2. Prevent Unwanted Sudden Location Redirects
    let lastUserInteraction = 0;
    ['click', 'touchstart', 'keydown'].forEach(evt => {
        document.addEventListener(evt, () => {
            lastUserInteraction = Date.now();
        }, true);
    });

    const origAssign = window.location.assign;
    window.location.assign = function(url) {
        if (Date.now() - lastUserInteraction > 2500) {
            console.log('[AdBlocker] Prevented non-user initiated location redirect:', url);
            window.parent.postMessage({ type: 'ADBLOCK_EVENT', action: 'redirect_prevented', url: url }, '*');
            return;
        }
        origAssign.call(window.location, url);
    };

    // 3. Remove Invisible Clickjacking Overlays
    function cleanClickjackOverlays() {
        const elements = document.querySelectorAll('div, a, span, iframe');
        elements.forEach(el => {
            const style = window.getComputedStyle(el);
            const isFixed = style.position === 'fixed' || style.position === 'absolute';
            const isFull = el.offsetWidth >= window.innerWidth * 0.8 && el.offsetHeight >= window.innerHeight * 0.8;
            const isTransparent = parseFloat(style.opacity) < 0.15 || style.backgroundColor === 'rgba(0, 0, 0, 0)' || style.visibility === 'hidden';
            const highZ = parseInt(style.zIndex, 10) > 50;

            if (isFixed && isFull && (isTransparent || highZ) && !el.querySelector('video')) {
                console.log('[AdBlocker] Removing clickjack overlay:', el);
                el.style.setProperty('pointer-events', 'none', 'important');
                el.style.setProperty('display', 'none', 'important');
            }
        });
    }

    // 4. Remove Common Ad Banner Containers
    const adSelectors = [
        '[id*="popunder"]', '[class*="popunder"]',
        '[id*="ad-"]', '[class*="ad-"]',
        '[id*="banner"]', '[class*="banner"]',
        'iframe[src*="doubleclick"]', 'iframe[src*="ad"]',
        '.ad-overlay', '.popup-overlay', '.click-shield'
    ];

    function cleanAds() {
        adSelectors.forEach(sel => {
            document.querySelectorAll(sel).forEach(el => {
                if (!el.querySelector('video')) {
                    el.remove();
                }
            });
        });
    }

    document.addEventListener('DOMContentLoaded', () => {
        cleanClickjackOverlays();
        cleanAds();
    });

    const observer = new MutationObserver(() => {
        cleanClickjackOverlays();
        cleanAds();
    });

    observer.observe(document.documentElement, { childList: true, subtree: true });
    setInterval(cleanClickjackOverlays, 1000);
})();
