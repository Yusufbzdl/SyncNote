import { formatTimestamp } from "./format";

export type ExportTemplateId =
  | "ACADEMIC_MINIMAL"
  | "CORNELL_NOTES"
  | "VISUAL_CARDS";

export interface ExportSettings {
  template: ExportTemplateId;
  includeSummary: boolean;
  customSummary: string;
  showBadges: boolean;
  qaSeparatePage: boolean;
  fontSize: "compact" | "standard";
  accentColor: string;
}

export interface CompiledNoteBlock {
  type: "heading" | "paragraph" | "list" | "blockquote" | "code" | "media" | "qa";
  level?: number;
  html?: string;
  text?: string;
  badges?: Array<{ kind: "time" | "page"; label: string }>;
  src?: string;
  caption?: string;
  mediaLabel?: string;
  question?: string;
  answer?: string;
}

function escapeHtml(str: string): string {
  return str
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

/**
 * Parses Tiptap note HTML into structured blocks for template compilation.
 */
export function parseNoteHtmlToBlocks(noteHtml: string): {
  contentBlocks: CompiledNoteBlock[];
  qaItems: Array<{ question: string; answer: string }>;
  autoSummary: string;
} {
  if (typeof window === "undefined" || !noteHtml) {
    return { contentBlocks: [], qaItems: [], autoSummary: "" };
  }

  const doc = new DOMParser().parseFromString(noteHtml, "text/html");
  const contentBlocks: CompiledNoteBlock[] = [];
  const qaItems: Array<{ question: string; answer: string }> = [];
  const summarySentences: string[] = [];

  Array.from(doc.body.children).forEach((el) => {
    const tag = el.tagName.toLowerCase();
    const dataType = el.getAttribute("data-type");

    if (dataType === "qa-item-node") {
      const question = el.getAttribute("question") || "";
      const answer = el.getAttribute("answer") || "";
      if (question.trim() || answer.trim()) {
        qaItems.push({ question, answer });
      }
      return;
    }

    if (dataType === "media-snippet-node") {
      const src = el.getAttribute("src") || "";
      const kind = el.getAttribute("kind") || "video-snapshot";
      const ts = el.getAttribute("timestampsec");
      const page = el.getAttribute("pdfpage");
      const caption = el.getAttribute("caption") || "";
      const mediaLabel =
        kind === "pdf-snippet"
          ? `[S. ${page || 1}]`
          : `[${formatTimestamp(Number(ts || 0))}]`;
      if (src) {
        contentBlocks.push({
          type: "media",
          src,
          caption,
          mediaLabel,
          badges: [
            {
              kind: kind === "pdf-snippet" ? "page" : "time",
              label: mediaLabel,
            },
          ],
        });
      }
      return;
    }

    // Extract inline timestamp/pdf badges
    const badges: Array<{ kind: "time" | "page"; label: string }> = [];
    el.querySelectorAll('span[data-type="timestamp-node"]').forEach((span) => {
      const sec = Number(span.getAttribute("data-seconds") ?? 0);
      const label = `[${formatTimestamp(sec)}]`;
      badges.push({ kind: "time", label });
      span.textContent = label;
    });
    el.querySelectorAll('span[data-type="pdf-snippet-node"]').forEach((span) => {
      const page = Number(span.getAttribute("data-page") ?? 1);
      const label = `[S. ${page}]`;
      badges.push({ kind: "page", label });
      span.textContent = label;
    });

    const plainText = (el.textContent || "").trim();
    if (!plainText) return;

    if (tag === "h1" || tag === "h2" || tag === "h3") {
      contentBlocks.push({
        type: "heading",
        level: Number(tag.slice(1)),
        text: plainText,
        html: el.innerHTML,
      });
    } else if (tag === "ul" || tag === "ol") {
      contentBlocks.push({
        type: "list",
        html: el.outerHTML,
        badges,
      });
    } else if (tag === "blockquote") {
      contentBlocks.push({
        type: "blockquote",
        html: el.innerHTML,
        badges,
      });
    } else if (tag === "pre") {
      contentBlocks.push({
        type: "code",
        text: el.textContent || "",
      });
    } else {
      contentBlocks.push({
        type: "paragraph",
        html: el.innerHTML,
        text: plainText,
        badges,
      });
      if (summarySentences.length < 3 && plainText.length > 20) {
        summarySentences.push(plainText.replace(/\[[^\]]+\]\s*/g, ""));
      }
    }
  });

  const autoSummary =
    summarySentences.length > 0
      ? summarySentences.join(" ")
      : "Bu oturumda alınan ders notlarının ve görsel kırpmaların yapılandırılmış özeti.";

  return { contentBlocks, qaItems, autoSummary };
}

export function compileStudyNoteHtml(params: {
  courseTitle: string;
  sessionTitle: string;
  dateLabel: string;
  noteHtml: string;
  settings: ExportSettings;
}): string {
  const { courseTitle, sessionTitle, dateLabel, noteHtml, settings } = params;
  const { contentBlocks, qaItems, autoSummary } = parseNoteHtmlToBlocks(noteHtml);
  const summaryText = settings.customSummary.trim() || autoSummary;

  const baseFont = settings.fontSize === "compact" ? "10.5pt" : "11.5pt";
  const accent = settings.accentColor || "#4F46E5";
  const isVisual = settings.template === "VISUAL_CARDS";
  const isCornell = settings.template === "CORNELL_NOTES";

  const renderBadgeVisibilityCss = settings.showBadges
    ? `
      span[data-type="timestamp-node"] {
        display: inline-block;
        background: #dbeafe;
        color: #1d4ed8;
        font-weight: 600;
        font-size: 0.8em;
        padding: 1px 5px;
        border-radius: 4px;
        margin-right: 4px;
      }
      span[data-type="pdf-snippet-node"] {
        display: inline-block;
        background: #f3e8ff;
        color: #7e22ce;
        font-weight: 600;
        font-size: 0.8em;
        padding: 1px 5px;
        border-radius: 4px;
        margin-right: 4px;
      }
    `
    : `
      span[data-type="timestamp-node"],
      span[data-type="pdf-snippet-node"] {
        display: none;
      }
    `;

  const renderContentBody = () => {
    if (isCornell) {
      const rows = contentBlocks
        .map((block) => {
          const cues =
            block.type === "heading"
              ? `<strong>${escapeHtml(block.text || "")}</strong>`
              : (block.badges || [])
                  .map(
                    (b) =>
                      `<span class="cue-badge ${
                        b.kind === "page" ? "cue-page" : "cue-time"
                      }">${escapeHtml(b.label)}</span>`
                  )
                  .join(" ");

          let right = "";
          if (block.type === "heading") {
            right = `<h${block.level || 2}>${block.html || ""}</h${block.level || 2}>`;
          } else if (block.type === "media") {
            right = `
              <div class="media-card">
                <img src="${block.src}" alt="${escapeHtml(block.caption || "")}" />
                ${block.caption ? `<div class="caption">${escapeHtml(block.caption)}</div>` : ""}
              </div>
            `;
          } else if (block.type === "code") {
            right = `<pre><code>${escapeHtml(block.text || "")}</code></pre>`;
          } else if (block.type === "blockquote") {
            right = `<blockquote>${block.html || ""}</blockquote>`;
          } else if (block.type === "list") {
            right = block.html || "";
          } else {
            right = `<p>${block.html || ""}</p>`;
          }

          return `
            <div class="cornell-row">
              <div class="cornell-cue">${settings.showBadges || block.type === "heading" ? cues : ""}</div>
              <div class="cornell-note">${right}</div>
            </div>
          `;
        })
        .join("");

      return `<div class="cornell-grid">${rows}</div>`;
    }

    if (isVisual) {
      return `
        <div class="visual-stack">
          ${contentBlocks
            .map((block) => {
              if (block.type === "heading") {
                return `<h${block.level || 2} class="visual-heading">${block.html || ""}</h${block.level || 2}>`;
              }
              if (block.type === "media") {
                return `
                  <div class="visual-card media-highlight">
                    ${settings.showBadges && block.mediaLabel ? `<span class="v-badge">${escapeHtml(block.mediaLabel)}</span>` : ""}
                    <img src="${block.src}" alt="${escapeHtml(block.caption || "")}" />
                    ${block.caption ? `<div class="caption">${escapeHtml(block.caption)}</div>` : ""}
                  </div>
                `;
              }
              if (block.type === "code") {
                return `<div class="visual-card"><pre><code>${escapeHtml(block.text || "")}</code></pre></div>`;
              }
              return `<div class="visual-card">${block.type === "list" ? block.html : `<p>${block.html || ""}</p>`}</div>`;
            })
            .join("")}
        </div>
      `;
    }

    // ACADEMIC_MINIMAL
    return contentBlocks
      .map((block) => {
        if (block.type === "heading") {
          return `<h${block.level || 2}>${block.html || ""}</h${block.level || 2}>`;
        }
        if (block.type === "media") {
          return `
            <div class="media-card">
              ${settings.showBadges && block.mediaLabel ? `<div class="media-tag">${escapeHtml(block.mediaLabel)}</div>` : ""}
              <img src="${block.src}" alt="${escapeHtml(block.caption || "")}" />
              ${block.caption ? `<div class="caption">${escapeHtml(block.caption)}</div>` : ""}
            </div>
          `;
        }
        if (block.type === "code") {
          return `<pre><code>${escapeHtml(block.text || "")}</code></pre>`;
        }
        if (block.type === "blockquote") {
          return `<blockquote>${block.html || ""}</blockquote>`;
        }
        if (block.type === "list") {
          return block.html || "";
        }
        return `<p>${block.html || ""}</p>`;
      })
      .join("");
  };

  const renderQaSection = () => {
    if (qaItems.length === 0) return "";
    const pageBreakClass = settings.qaSeparatePage ? "page-break" : "";
    return `
      <section class="qa-section ${pageBreakClass}">
        <h2 class="section-title">Kendini Test Et — Soru & Cevaplar</h2>
        <div class="qa-list">
          ${qaItems
            .map(
              (item, idx) => `
              <div class="qa-card">
                <div class="qa-q"><strong>S${idx + 1}:</strong> ${escapeHtml(item.question)}</div>
                <div class="qa-a"><strong>Cevap:</strong> ${escapeHtml(item.answer)}</div>
              </div>
            `
            )
            .join("")}
        </div>
      </section>
    `;
  };

  return `<!DOCTYPE html>
<html lang="tr">
<head>
  <meta charset="utf-8" />
  <title>${escapeHtml(sessionTitle)} — SyncNote Studio</title>
  <style>
    @page {
      size: A4;
      margin: 18mm 16mm;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      padding: ${isVisual ? "20px" : "24px 28px"};
      font-family: Inter, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      font-size: ${baseFont};
      line-height: 1.55;
      color: ${isVisual ? "#f8fafc" : "#0f172a"};
      background: ${isVisual ? "#0f172a" : "#ffffff"};
    }
    .doc-header {
      border-bottom: 2px solid ${accent};
      padding-bottom: 12px;
      margin-bottom: 18px;
      display: flex;
      justify-content: space-between;
      align-items: flex-end;
      gap: 12px;
    }
    .course-pill {
      display: inline-block;
      background: ${accent};
      color: #ffffff;
      font-size: 0.75em;
      font-weight: 600;
      padding: 2px 8px;
      border-radius: 999px;
      margin-bottom: 6px;
    }
    h1.doc-title {
      margin: 0;
      font-size: 1.45em;
      line-height: 1.25;
    }
    .doc-meta {
      font-size: 0.78em;
      color: ${isVisual ? "#94a3b8" : "#64748b"};
      text-align: right;
      white-space: nowrap;
    }
    .summary-box {
      border-left: 4px solid ${accent};
      background: ${isVisual ? "#1e293b" : "#f8fafc"};
      padding: 12px 14px;
      border-radius: 6px;
      margin-bottom: 20px;
    }
    .summary-title {
      font-size: 0.8em;
      font-weight: 700;
      text-transform: uppercase;
      letter-spacing: 0.04em;
      color: ${accent};
      margin-bottom: 4px;
    }
    h1, h2, h3 {
      color: ${isVisual ? "#f8fafc" : "#0f172a"};
      margin: 14px 0 6px;
    }
    h2 { font-size: 1.15em; border-bottom: 1px solid ${isVisual ? "#334155" : "#e2e8f0"}; padding-bottom: 3px; }
    p { margin: 6px 0; }
    blockquote {
      border-left: 3px solid ${accent};
      margin: 10px 0;
      padding: 4px 12px;
      color: ${isVisual ? "#cbd5e1" : "#475569"};
      background: ${isVisual ? "#1e293b" : "#f8fafc"};
    }
    pre {
      background: #020617;
      color: #e2e8f0;
      padding: 10px 12px;
      border-radius: 6px;
      font-size: 0.85em;
      overflow-x: auto;
    }
    .media-card {
      margin: 12px 0;
      border: 1px solid ${isVisual ? "#334155" : "#e2e8f0"};
      border-radius: 8px;
      padding: 8px;
      background: ${isVisual ? "#1e293b" : "#f8fafc"};
      page-break-inside: avoid;
    }
    .media-card img, .visual-card img {
      max-width: 100%;
      max-height: 260px;
      display: block;
      margin: 0 auto;
      border-radius: 4px;
    }
    .media-tag {
      font-size: 0.75em;
      font-weight: 600;
      color: ${accent};
      margin-bottom: 4px;
    }
    .caption {
      margin-top: 6px;
      font-size: 0.85em;
      color: ${isVisual ? "#cbd5e1" : "#475569"};
      text-align: center;
      font-style: italic;
    }
    /* Cornell Grid */
    .cornell-grid {
      border: 1px solid #cbd5e1;
      border-radius: 6px;
      overflow: hidden;
    }
    .cornell-row {
      display: flex;
      border-bottom: 1px solid #e2e8f0;
    }
    .cornell-row:last-child { border-bottom: none; }
    .cornell-cue {
      width: 28%;
      padding: 8px 10px;
      border-right: 2px solid ${accent};
      background: #f8fafc;
      font-size: 0.85em;
      color: #334155;
    }
    .cornell-note {
      width: 72%;
      padding: 8px 12px;
    }
    .cue-badge {
      display: inline-block;
      padding: 1px 5px;
      border-radius: 4px;
      font-weight: 600;
      font-size: 0.82em;
      margin-bottom: 2px;
    }
    .cue-time { background: #dbeafe; color: #1d4ed8; }
    .cue-page { background: #f3e8ff; color: #7e22ce; }
    /* Visual Cards */
    .visual-stack {
      display: flex;
      flex-direction: column;
      gap: 10px;
    }
    .visual-heading {
      color: ${accent};
      border-bottom: 1px solid #334155;
      padding-bottom: 4px;
    }
    .visual-card {
      background: #1e293b;
      border: 1px solid #334155;
      border-radius: 10px;
      padding: 10px 14px;
      page-break-inside: avoid;
    }
    .media-highlight {
      border-color: ${accent};
    }
    .v-badge {
      display: inline-block;
      background: ${accent};
      color: #fff;
      font-size: 0.75em;
      font-weight: 600;
      padding: 2px 6px;
      border-radius: 4px;
      margin-bottom: 6px;
    }
    /* Q&A Section */
    .qa-section {
      margin-top: 24px;
      padding-top: 12px;
      border-top: 2px solid ${accent};
    }
    .page-break {
      page-break-before: always;
    }
    .section-title {
      color: ${accent};
      border-bottom: none;
      margin-bottom: 10px;
    }
    .qa-list { display: flex; flex-direction: column; gap: 10px; }
    .qa-card {
      border: 1px solid ${isVisual ? "#334155" : "#fde68a"};
      background: ${isVisual ? "#1e293b" : "#fffbeb"};
      border-radius: 8px;
      padding: 10px 12px;
      page-break-inside: avoid;
    }
    .qa-q { margin-bottom: 4px; }
    .qa-a { color: ${isVisual ? "#cbd5e1" : "#334155"}; font-size: 0.94em; }
    ${renderBadgeVisibilityCss}
  </style>
</head>
<body>
  <header class="doc-header">
    <div>
      <div class="course-pill">${escapeHtml(courseTitle)}</div>
      <h1 class="doc-title">${escapeHtml(sessionTitle)}</h1>
    </div>
    <div class="doc-meta">
      <div>SyncNote Studio</div>
      <div>${escapeHtml(dateLabel)}</div>
    </div>
  </header>

  ${
    settings.includeSummary
      ? `
    <div class="summary-box">
      <div class="summary-title">Genel Özet</div>
      <div>${escapeHtml(summaryText)}</div>
    </div>
  `
      : ""
  }

  <main>
    ${renderContentBody()}
  </main>

  ${renderQaSection()}
</body>
</html>`;
}
