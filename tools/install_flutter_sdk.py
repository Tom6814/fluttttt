import json
import os
import shutil
import sys
import time
import zipfile
from pathlib import Path

import requests


def _download(url: str, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    for attempt in range(6):
        existing = dst.stat().st_size if dst.exists() else 0
        headers = {"Range": f"bytes={existing}-"} if existing > 0 else {}
        try:
            with requests.get(url, headers=headers, stream=True, timeout=60) as r:
                if r.status_code == 416:
                    return
                if existing > 0 and r.status_code == 200:
                    existing = 0
                r.raise_for_status()
                mode = "ab" if existing > 0 and r.status_code == 206 else "wb"
                with open(dst, mode) as f:
                    for chunk in r.iter_content(chunk_size=1024 * 256):
                        if chunk:
                            f.write(chunk)
            return
        except Exception:
            if attempt >= 5:
                raise
            time.sleep(2 + attempt)


def main() -> int:
    root = Path(__file__).resolve().parents[1]
    sdk_root = root / "tools" / "flutter_sdk"
    flutter_dir = sdk_root / "flutter"
    flutter_bat = flutter_dir / "bin" / "flutter.bat"
    if flutter_bat.exists():
        print(str(flutter_bat))
        return 0

    sdk_root.mkdir(parents=True, exist_ok=True)

    releases_url = "https://storage.googleapis.com/flutter_infra_release/releases/releases_windows.json"
    data = requests.get(releases_url, timeout=30).json()
    stable_hash = (data.get("current_release") or {}).get("stable")
    if not stable_hash:
        print("failed to resolve stable release")
        return 2

    rel = None
    for x in data.get("releases") or []:
        if x.get("hash") == stable_hash:
            rel = x
            break
    if not rel:
        print("failed to find stable release metadata")
        return 2

    archive = rel.get("archive")
    base = data.get("base_url") or "https://storage.googleapis.com/flutter_infra_release/releases"
    url = base.rstrip("/") + "/" + str(archive).lstrip("/")

    cache_dir = root / "tools" / ".cache"
    zip_path = cache_dir / "flutter_windows_stable.zip"

    _download(url, zip_path)

    if flutter_dir.exists():
        shutil.rmtree(flutter_dir, ignore_errors=True)
    with zipfile.ZipFile(zip_path, "r") as z:
        z.extractall(sdk_root)

    if not flutter_bat.exists():
        print("install failed: flutter.bat not found")
        return 2

    print(str(flutter_bat))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
