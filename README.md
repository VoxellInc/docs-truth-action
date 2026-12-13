# AI Docs Truth Gate (`VoxellInc/docs-truth-action`)

[![AI Docs Truth](https://api.voxell.ai/badge/github.com/voxellinc/docs-truth-action.svg)](https://voxell.ai/audit/?target=github.com%2Fvoxellinc%2Fdocs-truth-action)
[![MCP Registry](https://img.shields.io/badge/MCP_Registry-ai.voxell%2Fforge-0d6b4a)](https://github.com/VoxellInc/forge-mcp)
[![OpenVEX Verified](https://app.vciy.com/badge/openvex.svg)](https://vciy.com/verify)
[![Live CISA KEV](https://app.vciy.com/badge/kev.svg)](https://vciy.com/kev)

Automated CI gate for cross-document factual contradictions, RAG chunk readiness, and Generative Engine Optimization (GEO) citation density. Runs keyless out of the box and mints a live SVG truth badge for your `README.md` backed by [Voxell Forge](https://voxell.ai/forge/) and the [108-Domain AI Documentation Truth Leaderboard](https://voxell.ai/audit/).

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

## Interactive MCP & Autonomous Agent Provisioning (`ZeroClick`)

Run the same keyless X-Ray contradiction audits interactively from **OpenAI Codex CLI**, **Claude Code**, **Cursor**, or **Google Antigravity** over Streamable HTTP MCP (`https://api.voxell.ai/mcp/try`):

```bash
codex mcp add voxell-forge --url https://api.voxell.ai/mcp/try
claude mcp add --transport http voxell-forge https://api.voxell.ai/mcp/try
```

Autonomous CI and documentation agents can self-provision `FORGE_API_KEY` credentials for full-repo mode (`Free` `$0` or `Builder` `$49/mo`) without human OAuth via [https://agents.voxell.ai/llms.txt](https://agents.voxell.ai/llms.txt) and [https://agents.voxell.ai/manifest.json](https://agents.voxell.ai/manifest.json) (`ZC-Agent-Authorization: Bearer <fk_key>` on `402` purchase challenges).

## Keyless Mode vs Full-Repo `FORGE_API_KEY` Mode

| Capability | Keyless Mode (Default) | Full-Repo Mode (`FORGE_API_KEY`) |
| :--- | :--- | :--- |
| **Setup** | Zero secrets or signup required | Pass `forge-api-key: ${{ secrets.FORGE_API_KEY }}` |
| **Document Scope** | Public docs URL or up to `10` local Markdown files | Full local repository corpus via `forge-cli` |
| **Private Repositories** | Public URLs and up to `10` inline files | Supported across private repositories |
| **Contradiction & GEO Gate** | Cross-page contradiction count and `0` to `100` score | Bitemporal SCD-safe contradiction gate and VQS score |
| **Live SVG README Badge** | Included | Included |
| **Plan** | Free keyless tier | Free (`$0`) or Builder (`$19/mo` annual, `$24/mo` monthly) via [voxell.ai/pricing](https://voxell.ai/pricing/) or [agents.voxell.ai](https://agents.voxell.ai/llms.txt) |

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
| `report-url` | Public report card URL on [voxell.ai/audit/](https://voxell.ai/audit/). |

## Related References & Companion Security CI Gate

- **AI Documentation Truth Audit & Leaderboard:** [https://voxell.ai/audit/](https://voxell.ai/audit/)
- **RAG Contradiction Benchmark & Study:** [https://voxell.ai/compare/rag-contradiction-detection-benchmark/](https://voxell.ai/compare/rag-contradiction-detection-benchmark/) and [Ingot-8B-R3 Architecture Notes](https://voxell.ai/engineering/ingot_poured/)
- **Embedding & Vector Optimization Guides:** [https://voxell.ai/optimize/](https://voxell.ai/optimize/) | [Error Reference](https://voxell.ai/errors/) | [Forge Recipes](https://voxell.ai/forge/recipes/) | [Atlas Public Spaces](https://voxell.ai/atlas/)
- **Companion Vulnerability & VEX CI Gate:** Pair `docs-truth-action` with [`VoxellInc/vciy-action`](https://github.com/VoxellInc/vciy-action) powered by [Vesper Sovereign AI](https://vciy.com/vesper), [Vulnerability Decision Records](https://vciy.com/vdr), and [agents.vciy.com](https://agents.vciy.com/manifest.json).
- **Frontier Empirical Leaderboards & Receipt Verifier:** [Voxell Contradiction & MCP Leaderboard](https://voxell.ai/leaderboard/) | [VCIY CVE, KEV & OpenVEX Safety Leaderboard](https://vciy.com/leaderboard) | [Client-Side OpenVEX & SHA-256 Verifier](https://vciy.com/verify)

## Citation & License

Cite via [`CITATION.cff`](CITATION.cff). MIT License. Copyright (c) 2026 Voxell, Inc.
