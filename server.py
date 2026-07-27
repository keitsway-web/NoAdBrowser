import http.server
import socketserver
import urllib.request
import urllib.parse
import json
import re
import os
import socket
import sys

if hasattr(sys.stdout, 'reconfigure'):
    try:
        sys.stdout.reconfigure(encoding='utf-8')
    except Exception:
        pass


PORT = 8000
BASE_DIR = os.path.dirname(os.path.abspath(__file__))

def get_local_ip():
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        return ip
    except Exception:
        return "127.0.0.1"

# Read injected scripts
def load_script(filename):
    path = os.path.join(BASE_DIR, "scripts", filename)
    if os.path.exists(path):
        with open(path, "r", encoding="utf-8") as f:
            return f.read()
    return ""

adblock_script = load_script("injected-adblock.js")
timer_script = load_script("injected-timer.js")
detector_script = load_script("injected-videodetector.js")

class NoAdBrowserHandler(http.server.SimpleHTTPRequestHandler):
    def translate_path(self, path):
        # Serve static files from /public
        parsed = urllib.parse.urlparse(path)
        req_path = parsed.path
        if req_path == "/" or req_path == "/index.html":
            return os.path.join(BASE_DIR, "public", "index.html")
        elif req_path.startswith("/scripts/"):
            return os.path.join(BASE_DIR, req_path.lstrip("/"))
        else:
            return os.path.join(BASE_DIR, "public", req_path.lstrip("/"))

    def do_GET(self):
        parsed_url = urllib.parse.urlparse(self.path)
        params = urllib.parse.parse_qs(parsed_url.query)

        if parsed_url.path == "/proxy":
            self.handle_proxy(params)
        elif parsed_url.path == "/api/parse-hls":
            self.handle_parse_hls(params)
        elif parsed_url.path == "/api/download-mp4":
            self.handle_download_mp4(params)
        else:
            super().do_GET()

    # 1. Proxy Page Handler with Script Injection
    def handle_proxy(self, params):
        target_url = params.get("url", [None])[0]
        adblock = params.get("adblock", ["true"])[0] != "false"

        if not target_url:
            self.send_error(400, "url parameter is required")
            return

        try:
            req = urllib.request.Request(
                target_url,
                headers={
                    "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 14_3 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/14.0.2 Mobile/15E148 Safari/604.1"
                }
            )
            with urllib.request.urlopen(req, timeout=10) as response:
                html = response.read().decode("utf-8", errors="ignore")

            injected_js = f"""
            <script>
                {adblock_script if adblock else ''}
                {timer_script if adblock else ''}
                {detector_script}
            </script>
            """

            if "</head>" in html:
                html = html.replace("</head>", f"{injected_js}</head>")
            elif "<body>" in html:
                html = html.replace("<body>", f"<body>{injected_js}")
            else:
                html = injected_js + html

            content = html.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(content)))
            self.end_headers()
            self.wfile.write(content)

        except Exception as e:
            self.send_error(500, f"Proxy error: {str(e)}")

    # 2. HLS Resolution Parser Handler
    def handle_parse_hls(self, params):
        m3u8_url = params.get("url", [None])[0]
        if not m3u8_url:
            self.send_error(400, "url parameter required")
            return

        resolutions = []
        try:
            req = urllib.request.Request(m3u8_url, headers={"User-Agent": "Mozilla/5.0"})
            with urllib.request.urlopen(req, timeout=8) as response:
                content = response.read().decode("utf-8", errors="ignore")

            lines = content.splitlines()
            curr_w = curr_h = curr_bw = 0

            for line in lines:
                line = line.strip()
                if line.startswith("#EXT-X-STREAM-INF:"):
                    bw_match = re.search(r"BANDWIDTH=(\d+)", line)
                    if bw_match:
                        curr_bw = int(bw_match.group(1))
                    res_match = re.search(r"RESOLUTION=(\d+)x(\d+)", line)
                    if res_match:
                        curr_w = int(res_match.group(1))
                        curr_h = int(res_match.group(2))
                elif not line.startswith("#") and len(line) > 0:
                    stream_url = line if line.startswith("http") else urllib.parse.urljoin(m3u8_url, line)
                    
                    label = "Auto / Best"
                    if curr_h >= 1080: label = "1080p (FHD)"
                    elif curr_h >= 720: label = "720p (HD)"
                    elif curr_h >= 480: label = "480p (SD)"
                    elif curr_h >= 360: label = "360p"
                    elif curr_h > 0: label = f"{curr_h}p"
                    elif curr_bw > 0: label = f"{curr_bw / 1000000:.1f} Mbps"

                    resolutions.append({
                        "resolutionName": label,
                        "width": curr_w,
                        "height": curr_h,
                        "bandwidth": curr_bw,
                        "url": stream_url
                    })
                    curr_w = curr_h = curr_bw = 0

            if not resolutions:
                resolutions.append({"resolutionName": "Standard Quality", "width": 0, "height": 0, "bandwidth": 0, "url": m3u8_url})

            resolutions.sort(key=lambda x: (x["height"], x["bandwidth"]), reverse=True)

        except Exception as e:
            resolutions = [{"resolutionName": "Standard Quality", "url": m3u8_url}]

        res_data = json.dumps({"resolutions": resolutions}).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(res_data)))
        self.end_headers()
        self.wfile.write(res_data)

    # 3. Video Download Handler
    def handle_download_mp4(self, params):
        video_url = params.get("url", [None])[0]
        title = params.get("title", ["video"])[0]

        if not video_url:
            self.send_error(400, "url parameter required")
            return

        clean_title = re.sub(r'[^\w\-\u3040-\u30FF\u4E00-\u9FFF]', '_', title)[:40] or "video"
        filename = f"{clean_title}.mp4"

        self.send_response(200)
        self.send_header("Content-Type", "video/mp4")
        self.send_header("Content-Disposition", f'attachment; filename="{filename}"')
        self.end_headers()

        try:
            if ".m3u8" in video_url:
                req = urllib.request.Request(video_url, headers={"User-Agent": "Mozilla/5.0"})
                with urllib.request.urlopen(req, timeout=10) as response:
                    content = response.read().decode("utf-8", errors="ignore")

                segment_urls = []
                for line in content.splitlines():
                    trimmed = line.strip()
                    if not trimmed.startswith("#") and len(trimmed) > 0:
                        seg = trimmed if trimmed.startswith("http") else urllib.parse.urljoin(video_url, trimmed)
                        segment_urls.append(seg)

                for seg_url in segment_urls:
                    try:
                        sreq = urllib.request.Request(seg_url, headers={"User-Agent": "Mozilla/5.0"})
                        with urllib.request.urlopen(sreq, timeout=10) as sresp:
                            self.wfile.write(sresp.read())
                    except Exception as se:
                        print(f"Segment download error: {se}")
            else:
                req = urllib.request.Request(video_url, headers={"User-Agent": "Mozilla/5.0"})
                with urllib.request.urlopen(req, timeout=10) as response:
                    while True:
                        chunk = response.read(64 * 1024)
                        if not chunk: break
                        self.wfile.write(chunk)
        except Exception as e:
            print(f"Download stream error: {e}")

class ReusableTCPServer(socketserver.TCPServer):
    allow_reuse_address = True

if __name__ == "__main__":
    local_ip = get_local_ip()
    server_started = False

    for try_port in [8000, 8001, 8080, 8888]:
        try:
            httpd = ReusableTCPServer(("", try_port), NoAdBrowserHandler)
            PORT = try_port
            server_started = True
            break
        except OSError:
            continue

    if not server_started:
        print("Error: Ports 8000, 8001, 8080 are all occupied. Please close existing server processes.")
        sys.exit(1)

    print("==========================================================================")
    print(" NoAdBrowser PWA Server Running (Zero external dependencies!)")
    print(f" iPhone / iPad Safari Access URL: http://{local_ip}:{PORT}")
    print("==========================================================================")
    
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        print("\nServer stopped gracefully.")
        httpd.server_close()
