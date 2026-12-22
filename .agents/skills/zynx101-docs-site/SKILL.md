---
name: zynx101-docs-site
description: Maintain the bilingual Zynx101 tutorial, MkDocs Material configuration, navigation parity, prose conventions, and GitHub Pages deployment (zynx101.arriles.com). Use when editing chapters, adding pages, updating SUMMARY.md or mkdocs.yml, verifying code blocks, or debugging Pages builds.
---

# Zynx101 Docs & MkDocs Material Workflow

Detailed conventions live in [REFERENCE.md](REFERENCE.md).

## Core Rules

1. **Bilingual 1:1 parity**: Every page under `zh-CN/` must have a matching filename under `en/`, and both `SUMMARY.md` and `mkdocs.yml` `nav:` must stay synchronized.
2. **Self-contained links**: Never link out to private repositories or relative `../Zynx` paths. Keep all chapter links relative to the repository root (`zh-CN/...`, `en/...`).
3. **Clear, concrete technical prose**: Avoid vague buzzwords such as "心智模型" / "mental model"; prefer direct terms like "核心原理" / "Core Model", "运行机制" / "Execution Model", or the concrete compiler/memory concept.
4. **Honest safety & version labeling**: Match the current Zynx release (currently `0.2.3`). Preserve historical dates/measurements verbatim (e.g., Appendix D benchmarks).
5. **Privacy gate**: Always run `zynx-privacy-audit` before committing or pushing to this public repository (passing any private hostnames via `ZYNX_PRIVACY_BLOCK_DOMAINS` / `-BlockDomains`).

## Verification Commands

```bash
# 1. Privacy audit (strict)
ZYNX_PRIVACY_BLOCK_DOMAINS="<private-host>" bash .agents/skills/zynx-privacy-audit/scripts/check_privacy.sh --strict

# 2. Bilingual parity, relative links, and zynx code block compilation
bash scripts/check_docs.sh --zynxc <path-to-zynxc> --std-dir <path-to-std>

# 3. Strict MkDocs Material build (zero warnings / broken links)
python -m mkdocs build --strict
```

On Windows (`pwsh`):

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .agents/skills/zynx-privacy-audit/scripts/check_privacy.ps1 -Strict -BlockDomains "<private-host>"
pwsh -NoProfile -ExecutionPolicy Bypass -File scripts/check_docs.ps1 -Zynxc <path-to-zynxc.exe> -StdDir <path-to-std>
python -m mkdocs build --strict
```
