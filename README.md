# Facebook Image Saver

Saving 30 or 50 photos one by one from a Facebook post is tedious. I built this small tool so I can just paste a post link and grab every image at full resolution in a single run, already numbered in order.

Under the hood it uses [gallery-dl](https://github.com/mikf/gallery-dl) with a PowerShell wrapper that handles Facebook's `/share/p/...` short links and turns messy URLs into clean lowercase folder names.

## How to use it

You need Python 3 installed on Windows. That's it — you don't have to install any packages manually.

1. Clone this repo:
   ```powershell
   git clone https://github.com/redoy49/fb-image-saver.git
   cd fb-image-saver
   ```
2. Double-click `download_fb.bat` (or run `.\download_fb.ps1` in PowerShell). On the first run it will automatically install what it needs from `requirements.txt`.
3. Paste a Facebook post or `/share/p/...` link and hit Enter.
4. Your images will land in `downloads/<username>/` as `001.jpg`, `002.jpg`, and so on. If you download multiple posts from the same page, it automatically separates them into `<username>_2`, `<username>_3`, etc.

## Optional topic tags (for multiple posts from the same page)

If you want folders named by topic instead of `_2` or `_3`, add a short tag after `|` or pass it as a second argument:

- Interactive or `urls.txt`: `https://www.facebook.com/share/p/... | bcs` -> saves to `downloads/<username>_bcs/`
- PowerShell: `.\download_fb.ps1 "https://www.facebook.com/share/p/..." "ntrc"` -> saves to `downloads/<username>_ntrc/`

## Batch mode

If you have several posts to save at once, paste the links into `urls.txt` (one per line), run `download_fb.bat`, and type `batch` instead of a URL.

## Private or group posts

Public posts work right away without logging in. For private or group posts, export your Facebook cookies using the **Get cookies.txt LOCALLY** Chrome extension and save the file as `cookies.txt` inside this folder.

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
