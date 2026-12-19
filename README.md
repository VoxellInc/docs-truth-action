# AI Docs Truth Gate (`VoxellInc/docs-truth-action`)

[![AI Docs Truth](https://api.voxell.ai/badge/github.com/voxellinc/docs-truth-action.svg)](https://voxell.ai/audit/github.com/voxellinc/docs-truth-action/)
[![MCP Registry](https://img.shields.io/badge/MCP_Registry-ai.voxell%2Fforge-0d6b4a)](https://voxell.ai/mcp/#mcp-live-demo)
[![OpenVEX Verified](https://app.vciy.com/badge/openvex.svg)](https://vciy.com/verify)
[![Live CISA KEV](https://app.vciy.com/badge/kev.svg)](https://vciy.com/kev)

Automated CI gate for cross-document factual contradictions, RAG chunk readiness, and Generative Engine Optimization (GEO) citation density. Runs keyless out of the box and mints a live SVG truth badge for your `README.md` backed by [Voxell Forge](https://voxell.ai/forge/) and the [AI Documentation Truth Leaderboard](https://voxell.ai/audit/).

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

To audit uncommitted pull request Markdown edits, post a sticky PR report card comment, or enforce a hard CI gate across your full repository:

```yaml
name: Docs Truth Gate
on: [push, pull_request]
jobs:
  docs-truth:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      pull-requests: write
    steps:
      - uses: actions/checkout@v4
      - uses: VoxellInc/docs-truth-action@v1
        with:
          paths: 'README.md docs/'
          forge-api-key: ${{ secrets.FORGE_API_KEY }}
          fail-on-contradictions: 'true'
          min-score: '75'
          post-pr-comment: 'true'
```

## Live Badge + Space MCP Output

Every workflow run writes a full report card, an embeddable live badge snippet, and a 2-line Space MCP footer to `$GITHUB_STEP_SUMMARY` (and optionally to a sticky PR comment when `post-pr-comment: 'true'`):

```markdown
[![AI Docs Truth](https://api.voxell.ai/badge/github.com/owner/repo.svg)](https://voxell.ai/audit/github.com/owner/repo/)
```

## Space MCP Loop & Autonomous Agent Provisioning (`ZeroClick`)

Connect verified documentation Spaces and keyless X-Ray contradiction audits directly to **Claude Code**, **OpenAI Codex CLI**, **Cursor**, or **Google Antigravity** over Streamable HTTP MCP (`https://api.voxell.ai/mcp`):

```bash
claude mcp add --transport http voxell-forge https://api.voxell.ai/mcp
codex mcp add voxell-forge --url https://api.voxell.ai/mcp
```

```json
{
  "mcpServers": {
    "voxell-forge": {
      "url": "https://api.voxell.ai/mcp"
    }
  }
}
```

- **Interactive Live MCP Demo:** [https://voxell.ai/mcp/#mcp-live-demo](https://voxell.ai/mcp/#mcp-live-demo)
- **Retrieval Benchmarks & Receipts:** [https://voxell.ai/retrieval/](https://voxell.ai/retrieval/)
- **Public Docs Auditor & Leaderboard:** [https://voxell.ai/audit/](https://voxell.ai/audit/)

Autonomous CI and documentation agents can self-provision `FORGE_API_KEY` credentials for full-repo mode (`$0` Free, `$10` PAYG Wallet for `2,000` cited answers, `$24/mo` Builder, or `$129/mo` Team) without human OAuth via [https://agents.voxell.ai/llms.txt](https://agents.voxell.ai/llms.txt) and [https://agents.voxell.ai/manifest.json](https://agents.voxell.ai/manifest.json) (`ZC-Agent-Authorization: Bearer <fk_key>` on `402` purchase challenges).

## Keyless Mode vs Full-Repo `FORGE_API_KEY` Mode

| Capability | Keyless Mode (Default) | Full-Repo Mode (`FORGE_API_KEY`) |
| :--- | :--- | :--- |
| **Setup** | Zero secrets or signup required | Pass `forge-api-key: ${{ secrets.FORGE_API_KEY }}` |
| **Document Scope** | Public docs URL or up to `10` local Markdown files | Full local repository corpus via `forge-cli` |
| **Private Repositories** | Public URLs and up to `10` inline files | Supported across private repositories |
| **Contradiction & GEO Gate** | Cross-page contradiction count and `0` to `100` score | Bitemporal SCD-safe contradiction gate and VQS score |
| **Live SVG README Badge** | Included | Included |
| **Plan** | Free keyless tier | `$0` Free, `$10` PAYG Wallet (`2,000` cited answers), `$24/mo` Builder (`$19/mo` annual), or `$129/mo` Team via [voxell.ai/pricing](https://voxell.ai/pricing/) |

## Inputs

| Input | Required | Default | Description |
| :--- | :--- | :--- | :--- |
| `url` | No | `https://github.com/${{ github.repository }}` | Public documentation URL or site domain to audit. |
| `paths` | No | `''` | Glob or space-separated Markdown files or directories in the repository. |
| `forge-api-key` | No | `''` | Optional `FORGE_API_KEY` for full-repository contradiction and VQS gating via `forge-cli`. |
| `fail-on-contradictions` | No | `'false'` | Set to `'true'` to fail CI when `contradiction-count > 0`. |
| `min-score` | No | `'0'` | Minimum passing `overall-score` (`0` to `100`). |
| `post-pr-comment` | No | `'false'` | Upsert a sticky PR comment with the badge, report card, and Space MCP footer (`pull-requests: write`). |
| `github-token` | No | `${{ github.token }}` | Token used when `post-pr-comment` is `'true'`. |

## Outputs

| Output | Description |
| :--- | :--- |
| `grade` | Letter grade (`A+`, `A`, `B`, `C`, `D`, or `F`). |
| `overall-score` | Composite documentation truth and readiness score (`0` to `100`). |
| `rag-score` | RAG vector quality and retrieval readiness score (`0` to `100`). |
| `geo-score` | Generative Engine Optimization (GEO) citation readiness score (`0` to `100`). |
| `contradiction-count` | Number of cross-document factual or numeric contradictions detected. |
| `badge-markdown` | Markdown snippet: `[![AI Docs Truth](https://api.voxell.ai/badge/<target>.svg)](https://voxell.ai/audit/<target>/)`. |
| `report-url` | Public report card URL at `https://voxell.ai/audit/<target>/`. |
| `summary-markdown` | Full Markdown audit report card (with badge and Space MCP footer) for custom PR/Slack workflows. |

## Related References & Companion Security CI Gate

- **AI Documentation Truth Audit & Leaderboard:** [https://voxell.ai/audit/](https://voxell.ai/audit/)
- **Retrieval Benchmarks & Receipts:** [https://voxell.ai/retrieval/](https://voxell.ai/retrieval/) | [Live MCP Demo](https://voxell.ai/mcp/#mcp-live-demo)
- **RAG Contradiction Benchmark & Study:** [https://voxell.ai/compare/rag-contradiction-detection-benchmark/](https://voxell.ai/compare/rag-contradiction-detection-benchmark/) and [Ingot Architecture Notes](https://voxell.ai/engineering/ingot_poured/)
- **Embedding & Vector Optimization Guides:** [https://voxell.ai/optimize/](https://voxell.ai/optimize/) | [Error Reference](https://voxell.ai/errors/) | [Forge Recipes](https://voxell.ai/forge/recipes/) | [Atlas Public Spaces](https://voxell.ai/atlas/)
- **Companion Vulnerability & VEX MCP / CI Gate:** Connect `https://app.vciy.com/api/v1/mcp` or [`VoxellInc/vciy-action`](https://github.com/VoxellInc/vciy-action) powered by [Vesper Sovereign AI](https://vciy.com/vesper) and [Vulnerability Decision Records](https://vciy.com/vdr).

## Citation & License

Cite via [`CITATION.cff`](CITATION.cff). MIT License. Copyright (c) 2026 Voxell, Inc.
