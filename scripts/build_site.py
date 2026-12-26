"""Stage Zynx101 Markdown sources into a temporary child docs/ dir and build with MkDocs."""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOCS_STAGE = ROOT / "docs"
SITE_DIR = ROOT / "site"
CNAME = ROOT / "CNAME"

STAGE_FILES = ["index.md", "index.en.md", "SUMMARY.md", "LICENSE"]
STAGE_DIRS = ["zh-CN", "en", "assets", "stable"]  # REMOVE-AT-RELEASE: stable-stage


def main() -> int:
    if DOCS_STAGE.exists():
        shutil.rmtree(DOCS_STAGE)
    if SITE_DIR.exists():
        shutil.rmtree(SITE_DIR)

    DOCS_STAGE.mkdir(parents=True, exist_ok=True)
    try:
        for rel in STAGE_FILES:
            src = ROOT / rel
            if src.exists():
                shutil.copy2(src, DOCS_STAGE / rel)
        for rel in STAGE_DIRS:
            src = ROOT / rel
            if src.exists():
                shutil.copytree(src, DOCS_STAGE / rel)

        env = os.environ.copy()
        env.setdefault("NO_MKDOCS_2_WARNING", "1")
        subprocess.check_call(
            [sys.executable, "-m", "mkdocs", "build", "--strict"],
            cwd=str(ROOT),
            env=env,
        )

        if CNAME.exists():
            shutil.copy2(CNAME, SITE_DIR / "CNAME")
        print(f"Built site cleanly at {SITE_DIR}")
        return 0
    finally:
        if DOCS_STAGE.exists():
            shutil.rmtree(DOCS_STAGE)


if __name__ == "__main__":
    raise SystemExit(main())
