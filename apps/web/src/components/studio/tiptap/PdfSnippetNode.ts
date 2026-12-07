import { Node, mergeAttributes } from "@tiptap/core";
import { useStudioStore } from "@/store/useStudioStore";

export interface PdfSnippetNodeOptions {
  HTMLAttributes: Record<string, unknown>;
}

declare module "@tiptap/core" {
  interface Commands<ReturnType> {
    pdfSnippetNode: {
      insertPdfRef: (page: number) => ReturnType;
    };
  }
}

export const PdfSnippetNode = Node.create<PdfSnippetNodeOptions>({
  name: "pdfSnippetNode",
  group: "inline",
  inline: true,
  atom: true,

  addAttributes() {
    return {
      page: {
        default: 1,
        parseHTML: (element) => Number(element.getAttribute("data-page") ?? 1),
        renderHTML: (attributes) => ({
          "data-page": attributes.page,
        }),
      },
    };
  },

  parseHTML() {
    return [{ tag: 'span[data-type="pdf-snippet-node"]' }];
  },

  renderHTML({ HTMLAttributes, node }) {
    const page = Number(node.attrs.page ?? 1);
    return [
      "span",
      mergeAttributes(this.options.HTMLAttributes, HTMLAttributes, {
        "data-type": "pdf-snippet-node",
        class:
          "inline-flex items-center rounded bg-purple-500/15 px-1.5 py-0.5 text-xs font-semibold text-purple-600 dark:text-purple-400 cursor-pointer hover:bg-purple-500/25 transition mx-0.5 select-none align-baseline",
      }),
      `[S. ${page}]`,
    ];
  },

  addNodeView() {
    return ({ node }) => {
      const dom = document.createElement("span");
      const page = Number(node.attrs.page ?? 1);
      dom.setAttribute("data-type", "pdf-snippet-node");
      dom.setAttribute("data-page", String(page));
      dom.className =
        "inline-flex items-center rounded bg-purple-500/15 px-1.5 py-0.5 text-xs font-semibold text-purple-600 dark:text-purple-400 cursor-pointer hover:bg-purple-500/25 transition mx-0.5 select-none align-baseline";
      dom.textContent = `[S. ${page}]`;
      dom.title = `PDF ${page}. sayfaya git`;
      dom.contentEditable = "false";

      dom.addEventListener("click", (e) => {
        e.preventDefault();
        e.stopPropagation();
        useStudioStore.getState().jumpToPdfPage(page);
      });

      return { dom };
    };
  },

  addCommands() {
    return {
      insertPdfRef:
        (page: number) =>
        ({ commands }) => {
          return commands.insertContent([
            {
              type: this.name,
              attrs: { page },
            },
            { type: "text", text: " " },
          ]);
        },
    };
  },
});
