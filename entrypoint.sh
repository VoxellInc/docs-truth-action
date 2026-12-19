#!/usr/bin/env bash
set -euo pipefail

if [[ -n "${INPUT_FORGE_API_KEY:-}" && "${GITHUB_ACTIONS:-}" == "true" ]]; then
  echo "::add-mask::${INPUT_FORGE_API_KEY}"
fi

for cmd in curl jq; do
  if ! command -v "${cmd}" >/dev/null 2>&1; then
    echo "::error::Required command '${cmd}' is not installed on this runner."
    exit 1
  fi
done

API_BASE="${VOXELL_API_BASE:-https://api.voxell.ai}"
WEB_BASE="${VOXELL_WEB_BASE:-https://voxell.ai}"

RAW_URL="$(printf '%s' "${INPUT_URL:-}" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
RAW_PATHS="$(printf '%s' "${INPUT_PATHS:-}" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
FAIL_ON_CONTRADICTIONS="$(printf '%s' "${INPUT_FAIL_ON_CONTRADICTIONS:-false}" | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
MIN_SCORE_RAW="$(printf '%s' "${INPUT_MIN_SCORE:-0}" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"

if [[ -z "${MIN_SCORE_RAW}" ]]; then
  MIN_SCORE=0
elif [[ "${MIN_SCORE_RAW}" =~ ^[0-9]+$ ]] && (( MIN_SCORE_RAW >= 0 && MIN_SCORE_RAW <= 100 )); then
  MIN_SCORE="${MIN_SCORE_RAW}"
else
  echo "::error::Invalid min-score '${MIN_SCORE_RAW}': expected an integer from 0 to 100."
  exit 1
fi

TARGET_URL="${RAW_URL}"
if [[ -z "${TARGET_URL}" && -n "${GITHUB_REPOSITORY:-}" ]]; then
  SERVER_URL="${GITHUB_SERVER_URL:-https://github.com}"
  TARGET_URL="${SERVER_URL%/}/${GITHUB_REPOSITORY}"
fi

normalize_target_key() {
  local s="$1"
  s="${s#https://}"
  s="${s#http://}"
  s="${s%/}"
  s="${s%.git}"
  printf '%s' "${s}" | tr '[:upper:]' '[:lower:]'
}

urlencode() {
  jq -rn --arg v "$1" '$v | @uri'
}

compute_letter_grade() {
  local score="$1"
  local conflicts="$2"
  if (( conflicts > 0 )); then
    if (( score >= 75 )); then
      echo "C"
    elif (( score >= 55 )); then
      echo "D"
    else
      echo "F"
    fi
    return
  fi
  if (( score >= 95 )); then
    echo "A+"
  elif (( score >= 88 )); then
    echo "A"
  elif (( score >= 75 )); then
    echo "B"
  elif (( score >= 60 )); then
    echo "C"
  elif (( score >= 45 )); then
    echo "D"
  else
    echo "F"
  fi
}

# Count markdown files in current checkout for the >10 docs upgrade hint.
REPO_MD_COUNT=0
if [[ -d "." ]]; then
  REPO_MD_COUNT="$(find . -maxdepth 5 \
    \( -path '*/.*' -o -path './node_modules*' -o -path './vendor*' -o -path './dist*' -o -path './build*' -o -path './target*' \) -prune \
    -o -type f \( -iname '*.md' -o -iname '*.mdx' \) -print 2>/dev/null | wc -l | tr -d '[:space:]' || echo 0)"
fi

# Collect explicit local markdown files/directories when paths input is set.
declare -a RESOLVED_FILES=()
if [[ -n "${RAW_PATHS}" ]]; then
  shopt -s nullglob globstar 2>/dev/null || true
  # Intentional word-splitting across space-separated paths/globs.
  # shellcheck disable=SC2206
  RAW_TOKENS=( ${RAW_PATHS} )
  shopt -u nullglob globstar 2>/dev/null || true

  for tok in "${RAW_TOKENS[@]}"; do
    if [[ -d "${tok}" ]]; then
      while IFS= read -r -d '' f; do
        RESOLVED_FILES+=("${f#./}")
      done < <(find "${tok}" -maxdepth 5 \
        \( -path '*/.*' -o -path '*/node_modules*' -o -path '*/vendor*' -o -path '*/dist*' -o -path '*/build*' \) -prune \
        -o -type f \( -iname '*.md' -o -iname '*.mdx' -o -iname '*.txt' \) -print0 2>/dev/null | sort -z)
    elif [[ -f "${tok}" ]]; then
      RESOLVED_FILES+=("${tok#./}")
    fi
  done
fi

TARGET_KEY=""
if [[ -n "${TARGET_URL}" ]]; then
  TARGET_KEY="$(normalize_target_key "${TARGET_URL}")"
fi

GRADE=""
OVERALL_SCORE=0
RAG_SCORE=0
GEO_SCORE=0
CONTRADICTION_COUNT=0
DOC_COUNT=0
BADGE_SVG_URL=""
BADGE_MARKDOWN=""
REPORT_URL=""
FINDINGS_JSON="[]"
AUDIT_MODE="keyless"

CLEANUP_DIR=""
cleanup() {
  if [[ -n "${CLEANUP_DIR}" && -d "${CLEANUP_DIR}" ]]; then
    rm -rf "${CLEANUP_DIR}"
  fi
}
trap cleanup EXIT

# Mode 1: Authenticated full-repository local audit via forge-cli when forge-api-key is provided and local docs exist.
HAS_LOCAL_DOCS="false"
if (( ${#RESOLVED_FILES[@]} > 0 )) || (( REPO_MD_COUNT > 0 )); then
  HAS_LOCAL_DOCS="true"
fi

if [[ -n "${INPUT_FORGE_API_KEY:-}" && "${HAS_LOCAL_DOCS}" == "true" ]]; then
  AUDIT_MODE="forge-cli"
  mkdir -p "${HOME}/.local/bin"
  export PATH="${HOME}/.local/bin:${PATH}"
  if ! command -v forge-cli >/dev/null 2>&1; then
    curl -fsSL "${WEB_BASE}/install.sh" | sh >/dev/null
  fi

  AUDIT_SOURCE="."
  if (( ${#RESOLVED_FILES[@]} > 0 )); then
    CLEANUP_DIR="$(mktemp -d)"
    for rel in "${RESOLVED_FILES[@]}"; do
      dest="${CLEANUP_DIR}/${rel}"
      mkdir -p "$(dirname "${dest}")"
      cp "${rel}" "${dest}"
    done
    AUDIT_SOURCE="${CLEANUP_DIR}"
  fi

  CLI_OUT="$(FORGE_API_KEY="${INPUT_FORGE_API_KEY}" forge-cli audit "${AUDIT_SOURCE}" --contradictions --geo --max-chunks 500 --quiet)"
  RAG_SCORE="$(jq -r '(.score // .corpus_vqs // 0) | floor' <<<"${CLI_OUT}")"
  GEO_SCORE="$(jq -r '(.geo_score // .geo.geo_score // .score // 0) | floor' <<<"${CLI_OUT}")"
  CONTRADICTION_COUNT="$(jq -r '((.conflicts // []) | length)' <<<"${CLI_OUT}")"
  DOC_COUNT="$(jq -r '(.documents_scanned // 0)' <<<"${CLI_OUT}")"
  OVERALL_SCORE=$(( (RAG_SCORE * 60 + GEO_SCORE * 40 + 50) / 100 ))
  if (( CONTRADICTION_COUNT > 0 && OVERALL_SCORE > 74 )); then
    OVERALL_SCORE=74
  fi
  GRADE="$(jq -r '.grade // empty' <<<"${CLI_OUT}")"
  if [[ -z "${GRADE}" || "${CONTRADICTION_COUNT}" -gt 0 ]]; then
    GRADE="$(compute_letter_grade "${OVERALL_SCORE}" "${CONTRADICTION_COUNT}")"
  fi
  FINDINGS_JSON="$(jq -c '
    (
      [(.conflicts // [])[] | {
        kind: "contradiction",
        severity: "critical",
        doc_title: (.from // "docs"),
        issue: ("Conflicting claims on " + (.referent // "parameter") + ": " + (.claim_from // "") + " vs " + (.claim_to // "")),
        fix: ("Reconcile " + (.referent // "claim") + " across " + (.from // "doc A") + " and " + (.to // "doc B") + ".")
      }]
      +
      [(.geo.findings // [])[] | select((.chunk_score // 100) < 85) | {
        kind: "geo",
        severity: (if (.chunk_score // 100) < 45 then "high" else "medium" end),
        doc_title: (.doc_name // "docs"),
        issue: ((.issues // ["low_citation_density"]) | join("; ")),
        fix: (.recommendation // "Add concrete numbers, units, SLAs, or self-contained subject nouns.")
      }]
    )[:8]
  ' <<<"${CLI_OUT}")"

  # Best-effort public badge warm-up when TARGET_URL is public.
  if [[ -n "${TARGET_URL}" ]]; then
    PUB_REQ="$(jq -n --arg t "${TARGET_URL}" '{target: $t}')"
    PUB_RESP="$(curl -sS --max-time 15 -X POST "${API_BASE}/api/v1/public-audit" \
      -H "Content-Type: application/json" \
      -H "Accept: application/json" \
      -H "User-Agent: docs-truth-action/1.0.0 (+https://github.com/VoxellInc/docs-truth-action)" \
      -d "${PUB_REQ}" 2>/dev/null || true)"
    PUB_KEY="$(jq -r '.target_key // empty' <<<"${PUB_RESP}" 2>/dev/null || true)"
    if [[ -n "${PUB_KEY}" ]]; then
      TARGET_KEY="${PUB_KEY}"
    fi
  fi
else
  # Mode 2: Zero-config keyless audit via POST /api/v1/public-audit (and inline /api/v1/agent/xray if local paths were passed).
  PUB_OK="false"
  if [[ -n "${TARGET_URL}" ]]; then
    PUB_REQ="$(jq -n --arg t "${TARGET_URL}" '{target: $t}')"
    HTTP_TMP="$(mktemp)"
    HTTP_CODE="$(curl -sS --max-time 25 -o "${HTTP_TMP}" -w '%{http_code}' -X POST "${API_BASE}/api/v1/public-audit" \
      -H "Content-Type: application/json" \
      -H "Accept: application/json" \
      -H "User-Agent: docs-truth-action/1.0.0 (+https://github.com/VoxellInc/docs-truth-action)" \
      -d "${PUB_REQ}" || echo "000")"
    PUB_BODY="$(cat "${HTTP_TMP}")"
    rm -f "${HTTP_TMP}"

    if [[ "${HTTP_CODE}" == "200" ]]; then
      PUB_OK="true"
      TARGET_KEY="$(jq -r '.target_key // empty' <<<"${PUB_BODY}")"
      GRADE="$(jq -r '.grade // "B"' <<<"${PUB_BODY}")"
      OVERALL_SCORE="$(jq -r '(.overall_score // 0) | floor' <<<"${PUB_BODY}")"
      RAG_SCORE="$(jq -r '(.rag_score // 0) | floor' <<<"${PUB_BODY}")"
      GEO_SCORE="$(jq -r '(.geo_score // 0) | floor' <<<"${PUB_BODY}")"
      CONTRADICTION_COUNT="$(jq -r '(.contradiction_count // 0) | floor' <<<"${PUB_BODY}")"
      DOC_COUNT="$(jq -r '(.doc_count // 0) | floor' <<<"${PUB_BODY}")"
      BADGE_SVG_URL="$(jq -r '.badge_svg_url // empty' <<<"${PUB_BODY}")"
      FINDINGS_JSON="$(jq -c '(.findings // [])[:8]' <<<"${PUB_BODY}")"
    elif (( ${#RESOLVED_FILES[@]} == 0 )); then
      ERR_MSG="$(jq -r '.error // empty' <<<"${PUB_BODY}" 2>/dev/null || true)"
      echo "::error::Public docs audit failed for '${TARGET_URL}' (HTTP ${HTTP_CODE}): ${ERR_MSG:-unexpected response}"
      exit 1
    fi
  fi

  # If local paths were explicitly supplied in keyless mode (or public URL scan was unavailable), run keyless X-Ray on up to 10 local docs.
  if (( ${#RESOLVED_FILES[@]} > 0 )); then
    DOCS_ARRAY="[]"
    ADDED=0
    for rel in "${RESOLVED_FILES[@]}"; do
      if (( ADDED >= 10 )); then
        break
      fi
      if [[ ! -r "${rel}" ]]; then
        continue
      fi
      CONTENT="$(head -c 32768 "${rel}")"
      if [[ -z "$(printf '%s' "${CONTENT}" | tr -d '[:space:]')" ]]; then
        continue
      fi
      DOCS_ARRAY="$(jq -c --arg title "${rel}" --arg content "${CONTENT}" '. + [{title: $title, content: $content}]' <<<"${DOCS_ARRAY}")"
      ADDED=$(( ADDED + 1 ))
    done

    if (( ADDED > 0 )); then
      CORPUS_HINT="${GITHUB_REPOSITORY:-local-docs}"
      XRAY_REQ="$(jq -n --arg cname "${CORPUS_HINT}" --argjson docs "${DOCS_ARRAY}" '{corpus_name: $cname, documents: $docs}')"
      XRAY_TMP="$(mktemp)"
      XRAY_CODE="$(curl -sS --max-time 25 -o "${XRAY_TMP}" -w '%{http_code}' -X POST "${API_BASE}/api/v1/agent/xray" \
        -H "Content-Type: application/json" \
        -H "Accept: application/json" \
        -H "User-Agent: docs-truth-action/1.0.0 (+https://github.com/VoxellInc/docs-truth-action)" \
        -d "${XRAY_REQ}" || echo "000")"
      XRAY_BODY="$(cat "${XRAY_TMP}")"
      rm -f "${XRAY_TMP}"

      if [[ "${XRAY_CODE}" == "200" ]]; then
        X_RAG="$(jq -r '(.rag_readiness_score // 0) | floor' <<<"${XRAY_BODY}")"
        X_GEO="$(jq -r '(.geo_score // 0) | floor' <<<"${XRAY_BODY}")"
        X_CONFLICTS="$(jq -r '[(.free_findings // [])[] | select(.kind == "contradiction")] | length' <<<"${XRAY_BODY}")"
        X_OVERALL=$(( (X_RAG * 60 + X_GEO * 40 + 50) / 100 ))
        if (( X_CONFLICTS > 0 && X_OVERALL > 74 )); then
          X_OVERALL=74
        fi
        if [[ "${PUB_OK}" != "true" ]] || (( X_CONFLICTS > CONTRADICTION_COUNT )); then
          RAG_SCORE="${X_RAG}"
          GEO_SCORE="${X_GEO}"
          CONTRADICTION_COUNT="${X_CONFLICTS}"
          OVERALL_SCORE="${X_OVERALL}"
          GRADE="$(compute_letter_grade "${OVERALL_SCORE}" "${CONTRADICTION_COUNT}")"
          DOC_COUNT="${ADDED}"
          FINDINGS_JSON="$(jq -c '(.free_findings // [])[:8]' <<<"${XRAY_BODY}")"
        fi
      elif [[ "${PUB_OK}" != "true" ]]; then
        ERR_MSG="$(jq -r '.error // empty' <<<"${XRAY_BODY}" 2>/dev/null || true)"
        echo "::error::Keyless local X-Ray audit failed (HTTP ${XRAY_CODE}): ${ERR_MSG:-unexpected response}"
        exit 1
      fi
    fi
  fi

  if [[ "${PUB_OK}" != "true" && -z "${GRADE}" ]]; then
    echo "::error::Provide either a public 'url' (or run in a GitHub repository) or readable 'paths' to audit."
    exit 1
  fi
fi

if [[ -z "${TARGET_KEY}" ]]; then
  TARGET_KEY="github.com/${GITHUB_REPOSITORY:-voxellinc/docs-truth-action}"
  TARGET_KEY="$(printf '%s' "${TARGET_KEY}" | tr '[:upper:]' '[:lower:]')"
fi

TARGET_KEY="${TARGET_KEY#/}"
TARGET_KEY="${TARGET_KEY%/}"

if [[ -z "${BADGE_SVG_URL}" ]]; then
  BADGE_SVG_URL="${API_BASE}/badge/${TARGET_KEY}.svg"
fi

REPORT_URL="${WEB_BASE}/audit/${TARGET_KEY}/"
BADGE_MARKDOWN="[![AI Docs Truth](${BADGE_SVG_URL})](${REPORT_URL})"

RAW_SUMMARY_TMP="$(mktemp)"
SUMMARY_TMP="$(mktemp)"
{
  echo "## AI Docs Truth Report (${TARGET_KEY})"
  echo ""
  echo "${BADGE_MARKDOWN}"
  echo ""
  echo "| Metric | Result |"
  echo "| :--- | :--- |"
  echo "| **Grade** | **${GRADE}** |"
  echo "| **Overall Score** | \`${OVERALL_SCORE}/100\` |"
  echo "| **RAG Readiness** | \`${RAG_SCORE}/100\` |"
  echo "| **GEO Citation Readiness** | \`${GEO_SCORE}/100\` |"
  echo "| **Contradictions** | \`${CONTRADICTION_COUNT}\` |"
  echo "| **Documents Audited** | \`${DOC_COUNT}\` (${AUDIT_MODE}) |"
  echo "| **Live Report Card** | [${REPORT_URL}](${REPORT_URL}) |"
  echo ""

  FINDINGS_LEN="$(jq -r 'length' <<<"${FINDINGS_JSON}")"
  if (( FINDINGS_LEN > 0 )); then
    echo "### Top Findings"
    echo ""
    echo "| Type | Severity | Document | Issue | Recommended Fix |"
    echo "| :--- | :--- | :--- | :--- | :--- |"
    jq -r '.[] | "| `" + ((.kind // "geo") | tostring) + "` | **" + ((.severity // "medium") | tostring) + "** | `" + (((.doc_title // "docs") | tostring) | gsub("\\|"; "/")) + "` | " + (((.issue // "") | tostring) | gsub("[\\r\\n]+"; " ") | gsub("\\|"; "/")) + " | " + (((.fix // "") | tostring) | gsub("[\\r\\n]+"; " ") | gsub("\\|"; "/")) + " |"' <<<"${FINDINGS_JSON}"
    echo ""
  fi

  echo "### Add Live Truth Badge to README.md"
  echo ""
  echo '```markdown'
  echo "${BADGE_MARKDOWN}"
  echo '```'

  if [[ -z "${INPUT_FORGE_API_KEY:-}" ]] && (( REPO_MD_COUNT > 10 )); then
    echo ""
    echo "> **Full-Repo Gate (${REPO_MD_COUNT} Markdown files detected):** Keyless mode samples public pages (up to 10 docs). Add \`forge-api-key: \${{ secrets.FORGE_API_KEY }}\` (\`\$0\` Free, \`\$10\` PAYG Wallet / \`2,000\` cited answers, \`\$24/mo\` Builder, \`\$129/mo\` Team at [voxell.ai/pricing](https://voxell.ai/pricing/)) to gate all \`${REPO_MD_COUNT}\` docs on every PR."
  fi

  echo ""
  echo "---"
  echo "**Connect Verified Docs via Zero-Key HTTP MCP:** Wire Claude Code, Codex, or Cursor to \`${API_BASE}/mcp\` - try the [Live MCP Demo](${WEB_BASE}/mcp/#mcp-live-demo)."
  echo "**Benchmarks & Receipts:** Inspect retrieval benchmarks, contradiction proofs, and public Spaces at [${WEB_BASE}/retrieval/](${WEB_BASE}/retrieval/) and [${REPORT_URL}](${REPORT_URL})."
} > "${RAW_SUMMARY_TMP}"

python3 -c 'import pathlib, sys; p = pathlib.Path(sys.argv[1]); out = pathlib.Path(sys.argv[2]); out.write_text(p.read_text(encoding="utf-8").replace(chr(8212), " - ").replace(chr(8211), "-"), encoding="utf-8")' "${RAW_SUMMARY_TMP}" "${SUMMARY_TMP}"
rm -f "${RAW_SUMMARY_TMP}"

SUMMARY_CONTENT="$(cat "${SUMMARY_TMP}")"

if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
  cat "${SUMMARY_TMP}" >> "${GITHUB_STEP_SUMMARY}"
fi
cat "${SUMMARY_TMP}"
rm -f "${SUMMARY_TMP}"

POST_PR_COMMENT="$(printf '%s' "${INPUT_POST_PR_COMMENT:-false}" | tr '[:upper:]' '[:lower:]' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
GH_TOKEN="${INPUT_GITHUB_TOKEN:-${GITHUB_TOKEN:-}}"
if [[ "${POST_PR_COMMENT}" == "true" && -n "${GH_TOKEN}" && -n "${GITHUB_REPOSITORY:-}" && -n "${GITHUB_EVENT_PATH:-}" && -f "${GITHUB_EVENT_PATH}" ]]; then
  PR_NUM="$(jq -r '.pull_request.number // empty' "${GITHUB_EVENT_PATH}" 2>/dev/null || true)"
  if [[ -n "${PR_NUM}" ]]; then
    GH_API="${GITHUB_API_URL:-https://api.github.com}"
    MARKER="<!-- voxell-docs-truth-comment -->"
    COMMENTS_JSON="$(curl -sS --max-time 15 "${GH_API%/}/repos/${GITHUB_REPOSITORY}/issues/${PR_NUM}/comments?per_page=100" \
      -H "Accept: application/vnd.github+json" \
      -H "Authorization: Bearer ${GH_TOKEN}" \
      -H "X-GitHub-Api-Version: 2022-11-28" 2>/dev/null || echo "[]")"
    EXISTING_ID="$(jq -r --arg m "${MARKER}" '[.[]? | select((.body // "") | contains($m)) | .id][0] // empty' <<<"${COMMENTS_JSON}" 2>/dev/null || true)"
    COMMENT_PAYLOAD="$(jq -n --arg body "${MARKER}"$'\n'"${SUMMARY_CONTENT}" '{body: $body}')"
    if [[ -n "${EXISTING_ID}" ]]; then
      curl -sS --max-time 15 -X PATCH "${GH_API%/}/repos/${GITHUB_REPOSITORY}/issues/comments/${EXISTING_ID}" \
        -H "Accept: application/vnd.github+json" \
        -H "Authorization: Bearer ${GH_TOKEN}" \
        -H "Content-Type: application/json" \
        -H "X-GitHub-Api-Version: 2022-11-28" \
        -d "${COMMENT_PAYLOAD}" >/dev/null 2>&1 || echo "::warning::Unable to update PR comment."
    else
      curl -sS --max-time 15 -X POST "${GH_API%/}/repos/${GITHUB_REPOSITORY}/issues/${PR_NUM}/comments" \
        -H "Accept: application/vnd.github+json" \
        -H "Authorization: Bearer ${GH_TOKEN}" \
        -H "Content-Type: application/json" \
        -H "X-GitHub-Api-Version: 2022-11-28" \
        -d "${COMMENT_PAYLOAD}" >/dev/null 2>&1 || echo "::warning::Unable to create PR comment."
    fi
  fi
fi

if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
  {
    echo "grade=${GRADE}"
    echo "overall-score=${OVERALL_SCORE}"
    echo "rag-score=${RAG_SCORE}"
    echo "geo-score=${GEO_SCORE}"
    echo "contradiction-count=${CONTRADICTION_COUNT}"
    echo "badge-markdown=${BADGE_MARKDOWN}"
    echo "report-url=${REPORT_URL}"
    echo "summary-markdown<<VOXELL_EOF"
    echo "${SUMMARY_CONTENT}"
    echo "VOXELL_EOF"
  } >> "${GITHUB_OUTPUT}"
fi

GATE_FAILED="false"
if [[ "${FAIL_ON_CONTRADICTIONS}" == "true" ]] && (( CONTRADICTION_COUNT > 0 )); then
  echo "::error::AI Docs Truth gate failed: ${CONTRADICTION_COUNT} cross-document contradiction(s) detected."
  GATE_FAILED="true"
fi

if (( MIN_SCORE > 0 && OVERALL_SCORE < MIN_SCORE )); then
  echo "::error::AI Docs Truth gate failed: overall score ${OVERALL_SCORE}/100 is below min-score ${MIN_SCORE}/100."
  GATE_FAILED="true"
fi

if [[ "${GATE_FAILED}" == "true" ]]; then
  exit 1
fi
