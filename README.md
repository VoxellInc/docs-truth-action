# AI Docs Truth Gate (`VoxellInc/docs-truth-action`)

[![AI Docs Truth](https://api.voxell.ai/badge/github.com/voxellinc/docs-truth-action.svg)](https://voxell.ai/audit/?target=github.com%2Fvoxellinc%2Fdocs-truth-action)

Automated CI gate for cross-document factual contradictions, RAG chunk readiness, and Generative Engine Optimization (GEO) citation density. Runs keyless out of the box and mints a live SVG truth badge for your `README.md`.

## 5-Line Quickstart

Add `.github/workflows/docs-truth.yml` to any repository:

```yaml
on: [push, pull_request]
jobs:
  docs-truth:
    runs-on: ubuntu-latest
    steps:
      - uses: VoxellInc/docs-truth-action@v1
```

To audit uncommitted pull request Markdown edits or enforce a hard CI gate across your full repository:

```yaml
name: Docs Truth Gate
on: [push, pull_request]
jobs:
  docs-truth:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: VoxellInc/docs-truth-action@v1
        with:
          paths: 'README.md docs/'
          forge-api-key: ${{ secrets.FORGE_API_KEY }}
          fail-on-contradictions: 'true'
          min-score: '75'
```

## Live Badge Preview

Every workflow run writes a full report card and copy-pasteable badge snippet to `$GITHUB_STEP_SUMMARY`:

```markdown
[![AI Docs Truth](https://api.voxell.ai/badge/github.com/owner/repo.svg)](https://voxell.ai/audit/?target=github.com%2Fowner%2Frepo)
```

## Keyless Mode vs Full-Repo `FORGE_API_KEY` Mode

| Capability | Keyless Mode (Default) | Full-Repo Mode (`FORGE_API_KEY`) |
| :--- | :--- | :--- |
| **Setup** | Zero secrets or signup required | Pass `forge-api-key: ${{ secrets.FORGE_API_KEY }}` |
| **Document Scope** | Public docs URL or up to `10` local Markdown files | Full local repository corpus via `forge-cli` |
| **Private Repositories** | Public URLs and up to `10` inline files | Supported across private repositories |
| **Contradiction & GEO Gate** | Cross-page contradiction count and `0` to `100` score | Bitemporal SCD-safe contradiction gate and VQS score |
| **Live SVG README Badge** | Included | Included |
| **Plan** | Free keyless tier | Paid Precision / Team plan at [voxell.ai/pricing](https://voxell.ai/pricing/) |

## Inputs

| Input | Required | Default | Description |
| :--- | :--- | :--- | :--- |
| `url` | No | `https://github.com/${{ github.repository }}` | Public documentation URL or site domain to audit. |
| `paths` | No | `''` | Glob or space-separated Markdown files or directories in the repository. |
| `forge-api-key` | No | `''` | Optional `FORGE_API_KEY` for full-repository contradiction and VQS gating via `forge-cli`. |
| `fail-on-contradictions` | No | `'false'` | Set to `'true'` to fail CI when `contradiction-count > 0`. |
| `min-score` | No | `'0'` | Minimum passing `overall-score` (`0` to `100`). |

## Outputs

| Output | Description |
| :--- | :--- |
| `grade` | Letter grade (`A+`, `A`, `B`, `C`, `D`, or `F`). |
| `overall-score` | Composite documentation truth and readiness score (`0` to `100`). |
| `rag-score` | RAG vector quality and retrieval readiness score (`0` to `100`). |
| `geo-score` | Generative Engine Optimization (GEO) citation readiness score (`0` to `100`). |
| `contradiction-count` | Number of cross-document factual or numeric contradictions detected. |
| `badge-markdown` | Markdown snippet for the live AI Docs Truth SVG badge. |
| `report-url` | Public report card URL on `voxell.ai/audit/`. |

## License

MIT License. Copyright (c) 2026 Voxell, Inc.
