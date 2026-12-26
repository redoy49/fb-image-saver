# Facebook Image Saver

Saving 30 or 50 photos one by one from a Facebook post gets old fast. I put this together so I can just paste a post link and grab every image at full resolution in one go, numbered in order.

It uses [gallery-dl](https://github.com/mikf/gallery-dl) to pull the image links, then downloads them across 8 parallel threads so big posts finish in seconds. It also handles Facebook's `/share/p/...` short links, turns messy URLs into clean lowercase folder names, and opens the folder when it's done.

## How to use it

You just need Python 3 installed on Windows. You don't have to install any packages by hand.

1. Clone this repo:
   ```powershell
   git clone https://github.com/redoy49/fb-image-saver.git
   cd fb-image-saver
   ```
2. Double-click `download_fb.bat` (or run `.\download_fb.ps1` in PowerShell). On the first run it automatically installs what it needs from `requirements.txt`.
3. Paste a Facebook post or `/share/p/...` link and press Enter.
4. Your images will land in `downloads/<username>/` as `001.jpg`, `002.jpg`, and so on, and the folder opens automatically. If you grab multiple posts from the same page, they go into `<username>_2`, `<username>_3`, etc.

## Optional topic tags

If you're saving different topics from the same page (like BCS vs NTRC) and don't want `_2` or `_3`, add a short tag after `|` or pass it as a second argument:

- Interactive or `urls.txt`: `https://www.facebook.com/share/p/... | bcs` (saves to `downloads/<username>_bcs/`)
- PowerShell: `.\download_fb.ps1 "https://www.facebook.com/share/p/..." "ntrc"` (saves to `downloads/<username>_ntrc/`)

## Batch mode

To download several posts in one run, put the links in `urls.txt` (one per line), run `download_fb.bat`, and type `batch` instead of a URL.

## Private or group posts

Public posts work without logging in. For private or group posts, export your Facebook cookies with the **Get cookies.txt LOCALLY** Chrome extension and save the file as `cookies.txt` inside this folder.

## Files

```text
fb-image-saver/
├── download_fb.bat      # Double-click launcher for Windows
├── download_fb.ps1      # Resolves share links, normalizes folder names, opens folder
├── fast_download.py     # 8-thread parallel image downloader
├── gallery-dl.conf      # Extractor settings
├── requirements.txt     # Python dependencies (auto-installed on first run)
├── urls.txt             # Links for batch mode
├── cookies.txt          # Optional, gitignored (only needed for private posts)
├── downloads/           # Auto-created, gitignored
└── archive.sqlite3      # Auto-created, gitignored
```
