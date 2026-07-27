document.addEventListener('DOMContentLoaded', () => {
    const urlInput = document.getElementById('urlInput');
    const webFrame = document.getElementById('webFrame');
    const adblockToggleBtn = document.getElementById('adblockToggleBtn');
    const btnBack = document.getElementById('btnBack');
    const btnForward = document.getElementById('btnForward');
    const btnRefresh = document.getElementById('btnRefresh');
    const btnVideoDownload = document.getElementById('btnVideoDownload');
    const videoBadge = document.getElementById('videoBadge');

    const videoModal = document.getElementById('videoModal');
    const btnCloseVideoModal = document.getElementById('btnCloseVideoModal');
    const resolutionList = document.getElementById('resolutionList');
    const modalVideoTitle = document.getElementById('modalVideoTitle');

    let isAdBlockEnabled = true;
    let detectedVideos = [];

    // 1. Navigation & Address Bar
    urlInput.addEventListener('keydown', (e) => {
        if (e.key === 'Enter') {
            loadURL(urlInput.value);
        }
    });

    function loadURL(rawUrl) {
        let text = rawUrl.trim();
        if (!text) return;

        if (!text.startsWith('http://') && !text.startsWith('https://')) {
            if (text.includes('.') && !text.includes(' ')) {
                text = 'https://' + text;
            } else {
                text = `https://www.google.com/search?q=${encodeURIComponent(text)}`;
            }
        }

        urlInput.value = text;
        detectedVideos = [];
        updateVideoBadge();

        const proxyUrl = `/proxy?url=${encodeURIComponent(text)}&adblock=${isAdBlockEnabled}`;
        webFrame.src = proxyUrl;
    }

    // 2. AdBlocker Toggle
    adblockToggleBtn.addEventListener('click', () => {
        isAdBlockEnabled = !isAdBlockEnabled;
        if (isAdBlockEnabled) {
            adblockToggleBtn.classList.remove('disabled');
            adblockToggleBtn.innerHTML = '<span>🛡️ 広告ブロック ON</span>';
        } else {
            adblockToggleBtn.classList.add('disabled');
            adblockToggleBtn.innerHTML = '<span>⚠️ 広告ブロック OFF</span>';
        }
        loadURL(urlInput.value);
    });

    // 3. Toolbar Navigation Buttons
    btnRefresh.addEventListener('click', () => {
        webFrame.contentWindow.location.reload();
    });

    btnBack.addEventListener('click', () => {
        try { webFrame.contentWindow.history.back(); } catch (e) {}
    });

    btnForward.addEventListener('click', () => {
        try { webFrame.contentWindow.history.forward(); } catch (e) {}
    });

    // 4. PostMessage Event Handler (Receive detected videos from iframe)
    window.addEventListener('message', (event) => {
        if (!event.data) return;

        if (event.data.type === 'VIDEO_DETECTED') {
            const video = event.data;
            if (!detectedVideos.some(v => v.url === video.url)) {
                detectedVideos.push(video);
                updateVideoBadge();
            }
        } else if (event.data.type === 'ADBLOCK_EVENT') {
            console.log('[PWA App] AdBlock Event:', event.data.action, event.data.url);
        }
    });

    function updateVideoBadge() {
        if (detectedVideos.length > 0) {
            videoBadge.style.display = 'flex';
            videoBadge.textContent = detectedVideos.length;
            btnVideoDownload.classList.add('active');
        } else {
            videoBadge.style.display = 'none';
            btnVideoDownload.classList.remove('active');
        }
    }

    // 5. Video Resolution Modal & Download
    btnVideoDownload.addEventListener('click', async () => {
        if (detectedVideos.length === 0) return;

        const latestVideo = detectedVideos[detectedVideos.length - 1];
        modalVideoTitle.textContent = latestVideo.title || '動画ダウンロード';
        resolutionList.innerHTML = '<p style="color:var(--text-secondary);">解像度を解析中...</p>';
        videoModal.classList.add('active');

        if (latestVideo.videoType === 'm3u8') {
            try {
                const res = await fetch(`/api/parse-hls?url=${encodeURIComponent(latestVideo.url)}`);
                const data = await res.json();
                renderResolutions(data.resolutions || [], latestVideo.title);
            } catch (err) {
                renderResolutions([{ resolutionName: '標準画質 (Default)', url: latestVideo.url }], latestVideo.title);
            }
        } else {
            renderResolutions([{ resolutionName: 'MP4 直リンク (Original)', url: latestVideo.url }], latestVideo.title);
        }
    });

    function renderResolutions(resolutions, title) {
        resolutionList.innerHTML = '';
        resolutions.forEach(res => {
            const item = document.createElement('div');
            item.className = 'resolution-item';
            item.innerHTML = `
                <div>
                    <strong>${res.resolutionName}</strong>
                    ${res.width ? `<div style="font-size:11px; color:var(--text-secondary);">${res.width} x ${res.height}</div>` : ''}
                </div>
                <button class="download-btn-action">保存 (MP4)</button>
            `;
            item.addEventListener('click', () => {
                const downloadUrl = `/api/download-mp4?url=${encodeURIComponent(res.url)}&title=${encodeURIComponent(title || 'video')}`;
                window.location.href = downloadUrl;
                videoModal.classList.remove('active');
            });
            resolutionList.appendChild(item);
        });
    }

    btnCloseVideoModal.addEventListener('click', () => {
        videoModal.classList.remove('active');
    });
});
