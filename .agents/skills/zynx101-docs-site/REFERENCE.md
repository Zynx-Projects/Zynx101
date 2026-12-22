# Zynx101 Docs Site Reference

## Site Configuration

- **Generator**: `mkdocs-material` (`>=9.5,<10`, see `requirements.txt`).
- **Source root**: `docs_dir: docs` and `site_dir: site`. `scripts/build_site.py` stages `README.md`, `README.en.md`, `SUMMARY.md`, `LICENSE`, `zh-CN/`, and `en/` into a temporary gitignored `docs/` sibling directory, runs `mkdocs build --strict`, copies `CNAME` into `site/CNAME`, and cleans up `docs/` so Markdown files stay single-sourced at the repo root.
- **Excluded paths**: `.agents/`, `.github/`, `scripts/`, `site/`, `LICENSE`, `CNAME`, `mkdocs.yml`, `requirements.txt`, `SUMMARY.md`, and hidden dotfiles.
- **Custom domain**: `zynx101.arriles.com` (stored in `CNAME` and copied into `site/CNAME` by `.github/workflows/pages.yml`).
- **Deployment**: GitHub Actions (`.github/workflows/pages.yml`) runs privacy audit, bilingual parity check, and `mkdocs build --strict`, then deploys via `actions/deploy-pages@v4`.

## Adding a New Chapter

1. Create both `zh-CN/<NN>-<slug>.md` and `en/<NN>-<slug>.md`.
2. Add both entries to `README.md`, `README.en.md`, `SUMMARY.md`, and `mkdocs.yml`.
3. Add runnable ```` ```zynx ```` examples (or mark intentionally partial snippets without `fn main(` or with `// no-compile`).
4. Run `scripts/check_docs.{ps1,sh}`, `check_privacy.{ps1,sh} --strict`, and `python -m mkdocs build --strict`.

## Prose Checklist

- Replace any occurrence of "心智模型" or "mental model" with concrete engineering terms.
- State compiler boundaries honestly (no stack unwinding on panic/traps, unchecked raw pointer indexing, conservative `may-be-freed` `delete` tracking without alias analysis).
