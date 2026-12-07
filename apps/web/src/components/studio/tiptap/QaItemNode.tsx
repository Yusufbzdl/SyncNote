"use client";

import React from "react";
import { Node, mergeAttributes } from "@tiptap/core";
import { ReactNodeViewRenderer, NodeViewWrapper, NodeViewProps } from "@tiptap/react";
import { HelpCircle, Trash2 } from "lucide-react";

export interface QaItemAttrs {
  question: string;
  answer: string;
}

declare module "@tiptap/core" {
  interface Commands<ReturnType> {
    qaItemNode: {
      insertQaItem: (attrs?: Partial<QaItemAttrs>) => ReturnType;
    };
  }
}

function QaItemView({ node, updateAttributes, deleteNode }: NodeViewProps) {
  const { question, answer } = node.attrs as QaItemAttrs;

  return (
    <NodeViewWrapper className="my-4 not-prose">
      <div className="group rounded-xl border border-amber-500/30 bg-amber-500/5 p-3.5 space-y-2">
        <div className="flex items-center justify-between">
          <span className="inline-flex items-center gap-1.5 text-xs font-semibold text-amber-600 dark:text-amber-400">
            <HelpCircle className="h-3.5 w-3.5" />
            Çalışma Sorusu (Soru & Cevap)
          </span>
          <button
            type="button"
            onClick={deleteNode}
            title="Soruyu sil"
            className="rounded p-1 text-[var(--text-secondary)] opacity-0 group-hover:opacity-100 hover:bg-red-500/10 hover:text-red-500 transition"
          >
            <Trash2 className="h-3.5 w-3.5" />
          </button>
        </div>

        <input
          type="text"
          value={question ?? ""}
          onChange={(e) => updateAttributes({ question: e.target.value })}
          placeholder="Soru: Örn. AVL ağacında denge faktörü hangi aralıkta olmalıdır?"
          className="w-full rounded-lg border border-[var(--border-color)] bg-[var(--bg-panel)] px-3 py-1.5 text-xs font-medium text-[var(--text-primary)] placeholder:text-[var(--text-secondary)] focus:border-amber-500 focus:outline-none"
        />

        <textarea
          rows={2}
          value={answer ?? ""}
          onChange={(e) => updateAttributes({ answer: e.target.value })}
          placeholder="Cevap: {-1, 0, +1} aralığında tutulur..."
          className="w-full rounded-lg border border-[var(--border-color)] bg-[var(--bg-panel)] px-3 py-1.5 text-xs text-[var(--text-primary)] placeholder:text-[var(--text-secondary)] focus:border-amber-500 focus:outline-none resize-none"
        />
      </div>
    </NodeViewWrapper>
  );
}

export const QaItemNode = Node.create({
  name: "qaItemNode",
  group: "block",
  atom: true,
  draggable: true,

  addAttributes() {
    return {
      question: { default: "" },
      answer: { default: "" },
    };
  },

  parseHTML() {
    return [{ tag: 'div[data-type="qa-item-node"]' }];
  },

  renderHTML({ HTMLAttributes }) {
    return [
      "div",
      mergeAttributes(HTMLAttributes, { "data-type": "qa-item-node" }),
    ];
  },

  addNodeView() {
    return ReactNodeViewRenderer(QaItemView);
  },

  addCommands() {
    return {
      insertQaItem:
        (attrs) =>
        ({ commands }) => {
          return commands.insertContent([
            {
              type: this.name,
              attrs: {
                question: attrs?.question ?? "",
                answer: attrs?.answer ?? "",
              },
            },
            { type: "paragraph" },
          ]);
        },
    };
  },
});
