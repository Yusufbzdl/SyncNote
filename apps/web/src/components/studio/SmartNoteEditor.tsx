"use client";

import React, { useEffect, useRef, useState } from "react";
import { useEditor, EditorContent } from "@tiptap/react";
import StarterKit from "@tiptap/starter-kit";
import Placeholder from "@tiptap/extension-placeholder";
import {
  Heading1,
  Heading2,
  List,
  Code,
  Quote,
  Clock,
  FileText,
  Sparkles,
  HelpCircle,
} from "lucide-react";
import { TimestampNode } from "./tiptap/TimestampNode";
import { PdfSnippetNode } from "./tiptap/PdfSnippetNode";
import { MediaSnippetNode } from "./tiptap/MediaSnippetNode";
import { QaItemNode } from "./tiptap/QaItemNode";
import { useStudioStore } from "@/store/useStudioStore";
import { formatTimestamp } from "@/lib/format";

interface SmartNoteEditorProps {
  sessionId: string;
  initialHtml: string;
}

export function SmartNoteEditor({ sessionId, initialHtml }: SmartNoteEditorProps) {
  const {
    currentVideoTime,
    currentPdfPage,
    activeMediaTab,
    isPlaying,
    insertTimestampNonce,
    insertPdfRefNonce,
    pendingSnippet,
    pendingAiPatch,
    syncStatus,
    updateSessionNotes,
  } = useStudioStore();

  const [autoBadge, setAutoBadge] = useState(true);
  const autoBadgeRef = useRef(autoBadge);
  autoBadgeRef.current = autoBadge;

  const isInsertingAutoRef = useRef(false);

  const editor = useEditor({
    immediatelyRender: false,
    extensions: [
      StarterKit,
      Placeholder.configure({
        placeholder:
          "Not almaya başlayın... Video oynarken veya PDF açıkken satır başına otomatik zaman/sayfa rozeti eklenir.",
      }),
      TimestampNode,
      PdfSnippetNode,
      MediaSnippetNode,
      QaItemNode,
    ],
    content: initialHtml,
    editorProps: {
      attributes: {
        class: "prose prose-sm dark:prose-invert max-w-none focus:outline-none p-6",
      },
      handleTextInput: (view, from, _to, text) => {
        const { state } = view;
        const $pos = state.doc.resolve(from);
        const parent = $pos.parent;

        // Slash command `/soru ` -> insert QaItemNode
        if (
          text === " " &&
          parent.type.name === "paragraph" &&
          parent.textContent === "/soru"
        ) {
          const startOfPara = $pos.start() - 1;
          const endOfPara = $pos.end() + 1;
          setTimeout(() => {
            if (!editor || editor.isDestroyed) return;
            editor
              .chain()
              .focus()
              .deleteRange({ from: Math.max(0, startOfPara), to: endOfPara })
              .insertQaItem()
              .run();
          }, 0);
          return true;
        }

        if (!autoBadgeRef.current || isInsertingAutoRef.current) return false;

        // Only auto-prepend on an empty paragraph right when the user starts typing
        if (parent.type.name === "paragraph" && parent.content.size === 0) {
          const store = useStudioStore.getState();
          const useVideo = store.isPlaying || store.activeMediaTab === "video";

          isInsertingAutoRef.current = true;
          setTimeout(() => {
            if (!editor || editor.isDestroyed) {
              isInsertingAutoRef.current = false;
              return;
            }
            const cur = editor.state.selection.$from;
            const curParent = cur.parent;
            let hasBadge = false;
            curParent.forEach((child) => {
              if (
                child.type.name === "timestampNode" ||
                child.type.name === "pdfSnippetNode"
              ) {
                hasBadge = true;
              }
            });

            if (!hasBadge) {
              const startOfPara = cur.start();
              if (useVideo) {
                editor
                  .chain()
                  .insertContentAt(startOfPara, [
                    {
                      type: "timestampNode",
                      attrs: { seconds: Math.floor(store.currentVideoTime) },
                    },
                    { type: "text", text: " " },
                  ])
                  .run();
              } else {
                editor
                  .chain()
                  .insertContentAt(startOfPara, [
                    {
                      type: "pdfSnippetNode",
                      attrs: { page: store.currentPdfPage },
                    },
                    { type: "text", text: " " },
                  ])
                  .run();
              }
            }
            isInsertingAutoRef.current = false;
          }, 0);
        }
        return false;
      },
    },
    onUpdate: ({ editor: ed }) => {
      updateSessionNotes(sessionId, ed.getHTML());
    },
  });

  // Sync content when switching sessions
  useEffect(() => {
    if (editor && !editor.isDestroyed) {
      if (editor.getHTML() !== initialHtml) {
        editor.commands.setContent(initialHtml, false);
      }
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [sessionId]);

  // Listen to external timestamp insert button / shortcut
  useEffect(() => {
    if (insertTimestampNonce === 0 || !editor) return;
    editor.chain().focus().insertTimestamp(currentVideoTime).run();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [insertTimestampNonce]);

  // Listen to external PDF page ref insert button
  useEffect(() => {
    if (insertPdfRefNonce === 0 || !editor) return;
    editor.chain().focus().insertPdfRef(currentPdfPage).run();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [insertPdfRefNonce]);

  // Listen to AI synthesis patch (summary at top, missing terms & Q&A at bottom)
  useEffect(() => {
    if (!pendingAiPatch || !editor) return;
    const { summary, missingTerms, qaItems } = pendingAiPatch.payload;

    const topNodes: Array<Record<string, unknown>> = [
      {
        type: "blockquote",
        content: [
          {
            type: "paragraph",
            content: [
              { type: "text", marks: [{ type: "bold" }], text: "Genel Özet (AI): " },
              { type: "text", text: summary },
            ],
          },
        ],
      },
    ];

    editor.chain().focus().insertContentAt(0, topNodes).run();

    const endPos = editor.state.doc.content.size;
    const bottomNodes: Array<Record<string, unknown>> = [];

    if (missingTerms.length > 0) {
      bottomNodes.push({
        type: "heading",
        attrs: { level: 2 },
        content: [{ type: "text", text: "AI Tarafından Tamamlanan Kavramlar" }],
      });
      for (const item of missingTerms) {
        const inlineContent: Array<Record<string, unknown>> = [];
        if (typeof item.timestampSec === "number") {
          inlineContent.push({
            type: "timestampNode",
            attrs: { seconds: item.timestampSec },
          });
          inlineContent.push({ type: "text", text: " " });
        }
        inlineContent.push({
          type: "text",
          marks: [{ type: "bold" }],
          text: `${item.term}: `,
        });
        inlineContent.push({ type: "text", text: item.explanation });
        bottomNodes.push({ type: "paragraph", content: inlineContent });
      }
    }

    for (const qa of qaItems) {
      bottomNodes.push({
        type: "qaItemNode",
        attrs: { question: qa.question, answer: qa.answer },
      });
    }

    if (bottomNodes.length > 0) {
      editor.chain().insertContentAt(endPos, bottomNodes).run();
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [pendingAiPatch]);
  useEffect(() => {
    if (!pendingSnippet || !editor) return;
    editor
      .chain()
      .focus()
      .insertMediaSnippet({
        src: pendingSnippet.snippet.src,
        kind: pendingSnippet.snippet.kind,
        timestampSec: pendingSnippet.snippet.timestampSec ?? null,
        pdfPage: pendingSnippet.snippet.pdfPage ?? null,
        pdfRect: pendingSnippet.snippet.pdfRect ?? null,
        caption: pendingSnippet.snippet.caption ?? "",
      })
      .run();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [pendingSnippet]);

  if (!editor) return null;

  return (
    <div className="flex h-full flex-col bg-[var(--bg-panel)]">
      {/* Editor Toolbar */}
      <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[var(--border-color)] px-4 py-2 bg-[var(--bg-panel)]">
        <div className="flex items-center gap-1">
          <button
            type="button"
            onClick={() => editor.chain().focus().toggleHeading({ level: 1 }).run()}
            className={`rounded p-1.5 text-xs hover:bg-[var(--bg-subtle)] ${
              editor.isActive("heading", { level: 1 })
                ? "bg-indigo-500/15 text-indigo-600 dark:text-indigo-400"
                : "text-[var(--text-secondary)]"
            }`}
            title="Başlık 1"
          >
            <Heading1 className="h-4 w-4" />
          </button>
          <button
            type="button"
            onClick={() => editor.chain().focus().toggleHeading({ level: 2 }).run()}
            className={`rounded p-1.5 text-xs hover:bg-[var(--bg-subtle)] ${
              editor.isActive("heading", { level: 2 })
                ? "bg-indigo-500/15 text-indigo-600 dark:text-indigo-400"
                : "text-[var(--text-secondary)]"
            }`}
            title="Başlık 2"
          >
            <Heading2 className="h-4 w-4" />
          </button>
          <button
            type="button"
            onClick={() => editor.chain().focus().toggleBulletList().run()}
            className={`rounded p-1.5 text-xs hover:bg-[var(--bg-subtle)] ${
              editor.isActive("bulletList")
                ? "bg-indigo-500/15 text-indigo-600 dark:text-indigo-400"
                : "text-[var(--text-secondary)]"
            }`}
            title="Madde İşareti"
          >
            <List className="h-4 w-4" />
          </button>
          <button
            type="button"
            onClick={() => editor.chain().focus().toggleBlockquote().run()}
            className={`rounded p-1.5 text-xs hover:bg-[var(--bg-subtle)] ${
              editor.isActive("blockquote")
                ? "bg-indigo-500/15 text-indigo-600 dark:text-indigo-400"
                : "text-[var(--text-secondary)]"
            }`}
            title="Alıntı / Uyarı"
          >
            <Quote className="h-4 w-4" />
          </button>
          <button
            type="button"
            onClick={() => editor.chain().focus().toggleCodeBlock().run()}
            className={`rounded p-1.5 text-xs hover:bg-[var(--bg-subtle)] ${
              editor.isActive("codeBlock")
                ? "bg-indigo-500/15 text-indigo-600 dark:text-indigo-400"
                : "text-[var(--text-secondary)]"
            }`}
            title="Kod Bloğu"
          >
            <Code className="h-4 w-4" />
          </button>

          <div className="mx-1.5 h-4 w-px bg-[var(--border-color)]" />

          <button
            type="button"
            onClick={() => editor.chain().focus().insertTimestamp(currentVideoTime).run()}
            className="inline-flex items-center gap-1 rounded-md bg-blue-500/10 px-2 py-1 text-xs font-medium text-blue-600 dark:text-blue-400 hover:bg-blue-500/20 transition"
            title="Mevcut video saniyesini ekle"
          >
            <Clock className="h-3.5 w-3.5" />
            {formatTimestamp(currentVideoTime)}
          </button>
          <button
            type="button"
            onClick={() => editor.chain().focus().insertPdfRef(currentPdfPage).run()}
            className="inline-flex items-center gap-1 rounded-md bg-purple-500/10 px-2 py-1 text-xs font-medium text-purple-600 dark:text-purple-400 hover:bg-purple-500/20 transition"
            title="Mevcut PDF sayfasını ekle"
          >
            <FileText className="h-3.5 w-3.5" />
            S. {currentPdfPage}
          </button>
          <button
            type="button"
            onClick={() => editor.chain().focus().insertQaItem().run()}
            className="inline-flex items-center gap-1 rounded-md bg-amber-500/10 px-2 py-1 text-xs font-medium text-amber-600 dark:text-amber-400 hover:bg-amber-500/20 transition"
            title="Soru & Cevap çalışma kartı ekle"
          >
            <HelpCircle className="h-3.5 w-3.5" />
            Soru Ekle
          </button>
        </div>

        <button
          type="button"
          onClick={() => setAutoBadge(!autoBadge)}
          className={`inline-flex items-center gap-1 rounded-md px-2 py-1 text-[11px] font-medium border transition ${
            autoBadge
              ? "border-indigo-500/30 bg-indigo-500/10 text-indigo-600 dark:text-indigo-400"
              : "border-[var(--border-color)] text-[var(--text-secondary)]"
          }`}
          title="Yeni satıra başlarken otomatik zaman/sayfa rozeti ekle"
        >
          <Sparkles className="h-3 w-3" />
          Oto-Rozet: {autoBadge ? "Açık" : "Kapalı"}
        </button>
      </div>

      {/* Editor Body */}
      <div className="flex-1 overflow-y-auto">
        <EditorContent editor={editor} className="h-full" />
      </div>

      {/* Shortcut Hint Footer */}
      <div className="border-t border-[var(--border-color)] px-4 py-1.5 text-[11px] text-[var(--text-secondary)] flex items-center justify-between bg-[var(--bg-app)]">
        <span>
          Kısayollar: <kbd className="font-mono">Alt+Space</kbd> Oynat/Duraklat ·{" "}
          <kbd className="font-mono">Alt+←</kbd> 5sn Geri ·{" "}
          <kbd className="font-mono">Alt+S</kbd> Rozet Ekle
        </span>
        <span className="flex items-center gap-2 capitalize">
          <span>
            Aktif Kaynak: {isPlaying || activeMediaTab === "video" ? "Video" : "PDF"}
          </span>
          <span className="text-[10px] rounded bg-[var(--bg-subtle)] px-1.5 py-0.5">
            {syncStatus === "syncing"
              ? "Senkronize ediliyor..."
              : syncStatus === "synced"
              ? "Buluta Kaydedildi"
              : "Yerel Mod"}
          </span>
        </span>
      </div>
    </div>
  );
}
