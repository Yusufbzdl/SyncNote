import { Node, mergeAttributes } from "@tiptap/core";
import { formatTimestamp } from "@/lib/format";
import { useStudioStore } from "@/store/useStudioStore";

export interface TimestampNodeOptions {
  HTMLAttributes: Record<string, unknown>;
}

declare module "@tiptap/core" {
  interface Commands<ReturnType> {
    timestampNode: {
      insertTimestamp: (seconds: number) => ReturnType;
    };
  }
}

export const TimestampNode = Node.create<TimestampNodeOptions>({
  name: "timestampNode",
  group: "inline",
  inline: true,
  atom: true,

  addAttributes() {
    return {
      seconds: {
        default: 0,
        parseHTML: (element) => Number(element.getAttribute("data-seconds") ?? 0),
        renderHTML: (attributes) => ({
          "data-seconds": attributes.seconds,
        }),
      },
    };
  },

  parseHTML() {
    return [{ tag: 'span[data-type="timestamp-node"]' }];
  },

  renderHTML({ HTMLAttributes, node }) {
    const seconds = Number(node.attrs.seconds ?? 0);
    return [
      "span",
      mergeAttributes(this.options.HTMLAttributes, HTMLAttributes, {
        "data-type": "timestamp-node",
        class:
          "inline-flex items-center rounded bg-blue-500/15 px-1.5 py-0.5 text-xs font-semibold text-blue-600 dark:text-blue-400 cursor-pointer hover:bg-blue-500/25 transition mx-0.5 select-none align-baseline",
      }),
      `[${formatTimestamp(seconds)}]`,
    ];
  },

  addNodeView() {
    return ({ node }) => {
      const dom = document.createElement("span");
      const seconds = Number(node.attrs.seconds ?? 0);
      dom.setAttribute("data-type", "timestamp-node");
      dom.setAttribute("data-seconds", String(seconds));
      dom.className =
        "inline-flex items-center rounded bg-blue-500/15 px-1.5 py-0.5 text-xs font-semibold text-blue-600 dark:text-blue-400 cursor-pointer hover:bg-blue-500/25 transition mx-0.5 select-none align-baseline";
      dom.textContent = `[${formatTimestamp(seconds)}]`;
      dom.title = `Videoda ${formatTimestamp(seconds)} saniyesine git`;
      dom.contentEditable = "false";

      dom.addEventListener("click", (e) => {
        e.preventDefault();
        e.stopPropagation();
        useStudioStore.getState().seekToTimestamp(seconds);
      });

      return { dom };
    };
  },

  addCommands() {
    return {
      insertTimestamp:
        (seconds: number) =>
        ({ commands }) => {
          return commands.insertContent([
            {
              type: this.name,
              attrs: { seconds: Math.floor(seconds) },
            },
            { type: "text", text: " " },
          ]);
        },
    };
  },
});
