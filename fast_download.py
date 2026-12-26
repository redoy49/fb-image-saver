import argparse
import concurrent.futures
import os
import re
import subprocess
import sys
import threading
import urllib.parse as up

import requests

_thread_local = threading.local()
_print_lock = threading.Lock()


def get_session() -> requests.Session:
    if not hasattr(_thread_local, "session"):
        s = requests.Session()
        s.headers.update({"User-Agent": "Mozilla/5.0"})
        _thread_local.session = s
    return _thread_local.session


def get_ext(url: str) -> str:
    path = up.urlparse(url).path
    m = re.search(r"\.(jpg|jpeg|png|webp|gif)$", path, re.IGNORECASE)
    if m:
        ext = m.group(1).lower()
        return "jpg" if ext == "jpeg" else ext
    return "jpg"


def download_one(index: int, url: str, out_dir: str, stats: dict) -> None:
    ext = get_ext(url)
    dest = os.path.join(out_dir, f"{index:03d}.{ext}")
    if os.path.exists(dest) and os.path.getsize(dest) > 0:
        with _print_lock:
            stats["skipped"] += 1
            print_progress(stats)
        return

    session = get_session()
    for attempt in range(3):
        try:
            resp = session.get(url, timeout=15)
            resp.raise_for_status()
            with open(dest, "wb") as f:
                f.write(resp.content)
            with _print_lock:
                stats["saved"] += 1
                print_progress(stats)
            return
        except Exception:
            if attempt == 2:
                with _print_lock:
                    stats["failed"] += 1
                    print_progress(stats)


def print_progress(stats: dict) -> None:
    stats["step"] = (stats["step"] % 3) + 1
    dots = ("." * stats["step"]).ljust(3)
    done = stats["saved"] + stats["skipped"]
    sys.stdout.write(f"\r  Downloading{dots} {done} image(s)   ")
    sys.stdout.flush()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--url", required=True)
    parser.add_argument("--out-dir", required=True)
    parser.add_argument("--config", required=True)
    parser.add_argument("--cookies", default="")
    parser.add_argument("--cookies-from-browser", default="")
    parser.add_argument("--workers", type=int, default=8)
    args = parser.parse_args()

    os.makedirs(args.out_dir, exist_ok=True)

    cmd = [sys.executable, "-m", "gallery_dl", "-g", "--config", args.config]
    if args.cookies:
        cmd.extend(["--cookies", args.cookies])
    elif args.cookies_from_browser:
        cmd.extend(["--cookies-from-browser", args.cookies_from_browser])
    cmd.append(args.url)

    proc = subprocess.Popen(
        cmd,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        encoding="utf-8",
        errors="replace",
    )

    stats = {"saved": 0, "skipped": 0, "failed": 0, "step": 0}
    futures = []
    idx = 0

    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        assert proc.stdout is not None
        for raw_line in proc.stdout:
            line = raw_line.strip()
            if line.startswith("http://") or line.startswith("https://"):
                idx += 1
                futures.append(pool.submit(download_one, idx, line, args.out_dir, stats))

        concurrent.futures.wait(futures)

    stderr_text = proc.stderr.read().strip() if proc.stderr else ""
    ret = proc.wait()

    if idx > 0:
        sys.stdout.write("\n")
        sys.stdout.flush()

    if stats["saved"] > 0:
        rel_dir = os.path.basename(args.out_dir)
        print(f"  Done! Saved {stats['saved']} image(s) to downloads\\{rel_dir}")
    elif stats["skipped"] > 0:
        print(f"  Already downloaded ({stats['skipped']} image(s) skipped).")

    if stats["failed"] > 0:
        print(f"  Warning: {stats['failed']} image(s) failed to download.")

    if ret != 0 and idx == 0:
        if stderr_text:
            print(f"  {stderr_text}")
        return ret

    return 0 if idx > 0 else ret


if __name__ == "__main__":
    raise SystemExit(main())
