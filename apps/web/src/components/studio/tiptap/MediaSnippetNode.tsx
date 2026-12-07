"use client";

import React from "react";
import { Node, mergeAttributes } from "@tiptap/core";
import { ReactNodeViewRenderer, NodeViewWrapper, NodeViewProps } from "@tiptap/react";
import { Clock, FileText, Trash2 } from "lucide-react";
import { formatTimestamp } from "@/lib/format";
import { PdfRect, useStudioStore } from "@/store/useStudioStore";

export interface MediaSnippetAttrs {
  src: string;
  kind: "video-snapshot" | "pdf-snippet";
  timestampSec: number | null;
  pdfPage: number | null;
  pdfRect: PdfRect | null;
  caption: string;
}

declare module "@tiptap/core" {
  interface Commands<ReturnType> {
    mediaSnippetNode: {
      insertMediaSnippet: (attrs: Partial<MediaSnippetAttrs> & { src: string }) => ReturnType;
    };
  }
}

function MediaSnippetView({ node, updateAttributes, deleteNode }: NodeViewProps) {
  const { src, kind, timestampSec, pdfPage, pdfRect, caption } =
    node.attrs as MediaSnippetAttrs;

  const handleBadgeClick = () => {
    const store = useStudioStore.getState();
    if (kind === "video-snapshot" && typeof timestampSec === "number") {
      store.seekToTimestamp(timestampSec);
    } else if (kind === "pdf-snippet" && typeof pdfPage === "number") {
      store.jumpToPdfPage(pdfPage, pdfRect ?? undefined);
    }
  };

  return (
    <NodeViewWrapper className="my-4 not-prose">
      <figure className="group relative overflow-hidden rounded-xl border border-[var(--border-color)] bg-[var(--bg-app)] shadow-sm">
        <div className="flex items-center justify-between border-b border-[var(--border-color)] bg-[var(--bg-panel)] px-3 py-1.5">
          <button
            type="button"
            onClick={handleBadgeClick}
            className={`inline-flex items-center gap-1.5 rounded px-2 py-0.5 text-xs font-semibold transition ${
              kind === "video-snapshot"
                ? "bg-blue-500/15 text-blue-600 dark:text-blue-400 hover:bg-blue-500/25"
                : "bg-purple-500/15 text-purple-600 dark:text-purple-400 hover:bg-purple-500/25"
            }`}
          >
            {kind === "video-snapshot" ? (
              <>
                <Clock className="h-3 w-3" />
                [{formatTimestamp(timestampSec ?? 0)}] Video Karesi
              </>
            ) : (
              <>
                <FileText className="h-3 w-3" />
                [S. {pdfPage ?? 1}] PDF Kırpması
              </>
            )}
          </button>

          <button
            type="button"
            onClick={deleteNode}
            title="Görseli kaldır"
            className="rounded p-1 text-[var(--text-secondary)] opacity-0 group-hover:opacity-100 hover:bg-red-500/10 hover:text-red-500 transition"
          >
            <Trash2 className="h-3.5 w-3.5" />
          </button>
        </div>

        <div className="flex justify-center bg-slate-950/5 dark:bg-black/30 p-3">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img
            src={src}
            alt={caption || "Kırpılan ders görseli"}
            className="max-h-80 rounded-lg object-contain shadow-sm"
          />
        </div>

        <figcaption className="border-t border-[var(--border-color)] bg-[var(--bg-panel)] px-3 py-2">
          <input
            type="text"
            value={caption ?? ""}
            onChange={(e) => updateAttributes({ caption: e.target.value })}
            placeholder="Bu görsel için açıklama ekleyin..."
            className="w-full bg-transparent text-xs text-[var(--text-primary)] placeholder:text-[var(--text-secondary)] focus:outline-none"
          />
        </figcaption>
      </figure>
    </NodeViewWrapper>
  );
}

export const MediaSnippetNode = Node.create({
  name: "mediaSnippetNode",
  group: "block",
  atom: true,
  draggable: true,

  addAttributes() {
    return {
      src: { default: "" },
      kind: { default: "video-snapshot" },
      timestampSec: { default: null },
      pdfPage: { default: null },
      pdfRect: { default: null },
      caption: { default: "" },
    };
  },

  parseHTML() {
    return [{ tag: 'div[data-type="media-snippet-node"]' }];
  },

  renderHTML({ HTMLAttributes }) {
    return [
      "div",
      mergeAttributes(HTMLAttributes, { "data-type": "media-snippet-node" }),
    ];
  },

  addNodeView() {
    return ReactNodeViewRenderer(MediaSnippetView);
  },

  addCommands() {
    return {
      insertMediaSnippet:
        (attrs) =>
        ({ commands }) => {
          return commands.insertContent([
            {
              type: this.name,
              attrs,
            },
            { type: "paragraph" },
          ]);
        },
    };
  },
});
