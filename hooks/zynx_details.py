"""MkDocs hook enabling Markdown rendering inside raw HTML <details> blocks."""

from __future__ import annotations

import re

_DETAILS_OPEN_RE = re.compile(r"^(\s*)<details>\s*$")
_FENCE_RE = re.compile(r"^\s*```")


def on_page_markdown(markdown: str, **kwargs) -> str:
    lines = markdown.splitlines()
    in_fence = False
    changed = False
    for idx, line in enumerate(lines):
        if _FENCE_RE.match(line):
            in_fence = not in_fence
            continue
        if in_fence:
            continue
        m = _DETAILS_OPEN_RE.match(line)
        if m:
            lines[idx] = f'{m.group(1)}<details markdown="1">'
            changed = True
    if not changed:
        return markdown
    return "\n".join(lines) + ("\n" if markdown.endswith("\n") else "")
