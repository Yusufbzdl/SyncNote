"use client";

import React, { useEffect, useRef, useState } from "react";
import dynamic from "next/dynamic";
import {
  ArrowLeft,
  Sparkles,
  FileDown,
  Sun,
  Moon,
  Video,
  FileText,
  Columns2,
  Columns3,
} from "lucide-react";
import { useStudioStore } from "@/store/useStudioStore";
import { VideoPlayerPanel } from "./VideoPlayerPanel";
import { SmartNoteEditor } from "./SmartNoteEditor";
import { ExportModal } from "./ExportModal";
import { AiAssistantModal } from "./AiAssistantModal";

const PdfViewerPanel = dynamic(
  () => import("./PdfViewerPanel").then((m) => m.PdfViewerPanel),
  { ssr: false }
);

export function StudioWorkspace() {
  const {
    theme,
    toggleTheme,
    courses,
    sessions,
    activeSessionId,
    closeSession,
    layoutMode,
    setLayoutMode,
    activeMediaTab,
    setActiveMediaTab,
    splitRatio,
    setSplitRatio,
    triggerTogglePlay,
    triggerRewind5s,
    triggerCaptureFrame,
    triggerInsertPdfRef,
  } = useStudioStore();

  const containerRef = useRef<HTMLDivElement>(null);
  const draggingRef = useRef(false);
  const [exportOpen, setExportOpen] = useState(false);
  const [aiOpen, setAiOpen] = useState(false);

  const session = sessions.find((s) => s.id === activeSessionId);
  const course = courses.find((c) => c.id === session?.courseId);

  // Global Studio Keyboard Shortcuts (Alt+Space, Alt+ArrowLeft, Alt+S)
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (!e.altKey) return;
      if (e.code === "Space") {
        e.preventDefault();
        triggerTogglePlay();
      } else if (e.code === "ArrowLeft") {
        e.preventDefault();
        triggerRewind5s();
      } else if (e.key.toLowerCase() === "s") {
        e.preventDefault();
        if (useStudioStore.getState().activeMediaTab === "video") {
          triggerCaptureFrame();
        } else {
          triggerInsertPdfRef();
        }
      }
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, [triggerTogglePlay, triggerRewind5s, triggerCaptureFrame, triggerInsertPdfRef]);

  // Draggable resizer handlers
  useEffect(() => {
    const onMouseMove = (e: MouseEvent) => {
      if (!draggingRef.current || !containerRef.current) return;
      const rect = containerRef.current.getBoundingClientRect();
      const pct = ((e.clientX - rect.left) / rect.width) * 100;
      setSplitRatio(pct);
    };
    const onMouseUp = () => {
      draggingRef.current = false;
      document.body.style.cursor = "";
    };
    window.addEventListener("mousemove", onMouseMove);
    window.addEventListener("mouseup", onMouseUp);
    return () => {
      window.removeEventListener("mousemove", onMouseMove);
      window.removeEventListener("mouseup", onMouseUp);
    };
  }, [setSplitRatio]);

  if (!session) return null;

  return (
    <div className="flex h-screen flex-col overflow-hidden bg-[var(--bg-app)] text-[var(--text-primary)]">
      {/* Üst Araç Çubuğu (Header Bar - 48px) */}
      <header className="flex h-12 shrink-0 items-center justify-between border-b border-[var(--border-color)] bg-[var(--bg-panel)] px-4">
        {/* Sol: Geri + Ders Adı + Oturum Başlığı */}
        <div className="flex items-center gap-3 min-w-0">
          <button
            type="button"
            onClick={closeSession}
            className="inline-flex items-center gap-1 rounded-lg px-2 py-1 text-xs font-medium text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
          >
            <ArrowLeft className="h-4 w-4" />
            Panel
          </button>
          <div className="h-4 w-px bg-[var(--border-color)]" />
          <div className="flex items-center gap-2 min-w-0">
            {course && (
              <span
                className="hidden sm:inline-flex items-center rounded-full px-2 py-0.5 text-[11px] font-medium text-white shrink-0"
                style={{ backgroundColor: course.colorHex }}
              >
                {course.title}
              </span>
            )}
            <span className="truncate text-sm font-semibold">{session.title}</span>
          </div>
        </div>

        {/* Orta: Düzen Değiştirici */}
        <div className="hidden md:flex items-center rounded-lg border border-[var(--border-color)] bg-[var(--bg-app)] p-0.5 text-xs">
          <button
            type="button"
            onClick={() => setLayoutMode("video-note")}
            className={`inline-flex items-center gap-1.5 rounded-md px-2.5 py-1 font-medium transition ${
              layoutMode === "video-note"
                ? "bg-indigo-600 text-white"
                : "text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
            }`}
          >
            <Columns2 className="h-3.5 w-3.5" />
            Video + Not
          </button>
          <button
            type="button"
            onClick={() => setLayoutMode("pdf-note")}
            className={`inline-flex items-center gap-1.5 rounded-md px-2.5 py-1 font-medium transition ${
              layoutMode === "pdf-note"
                ? "bg-indigo-600 text-white"
                : "text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
            }`}
          >
            <FileText className="h-3.5 w-3.5" />
            PDF + Not
          </button>
          <button
            type="button"
            onClick={() => setLayoutMode("triple")}
            className={`inline-flex items-center gap-1.5 rounded-md px-2.5 py-1 font-medium transition ${
              layoutMode === "triple"
                ? "bg-indigo-600 text-white"
                : "text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
            }`}
          >
            <Columns3 className="h-3.5 w-3.5" />
            Video + PDF + Not
          </button>
        </div>

        {/* Sağ: AI & PDF Export + Tema */}
        <div className="flex items-center gap-2">
          <button
            type="button"
            onClick={() => setAiOpen(true)}
            title="Video transkriptinden AI ile eksikleri tamamlama ve soru üretme"
            className="hidden lg:inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-color)] px-3 py-1.5 text-xs font-medium text-[var(--text-primary)] hover:bg-[var(--bg-subtle)] transition"
          >
            <Sparkles className="h-3.5 w-3.5 text-amber-500" />
            AI ile Eksikleri Tamamla
          </button>
          <button
            type="button"
            onClick={() => setExportOpen(true)}
            title="Estetik PDF Derleme ve Önizleme Stüdyosu"
            className="inline-flex items-center gap-1.5 rounded-lg bg-indigo-600 px-3 py-1.5 text-xs font-medium text-white hover:bg-indigo-500 transition shadow-sm"
          >
            <FileDown className="h-3.5 w-3.5" />
            PDF Olarak Derle
          </button>
          <button
            type="button"
            onClick={toggleTheme}
            className="rounded-lg p-1.5 text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
            title="Tema Değiştir"
          >
            {theme === "light" ? <Moon className="h-4 w-4" /> : <Sun className="h-4 w-4" />}
          </button>
        </div>
      </header>

      {/* Bölünmüş Stüdyo Çalışma Alanı */}
      <div ref={containerRef} className="flex flex-1 overflow-hidden">
        {layoutMode === "triple" ? (
          <>
            {/* 3'lü Bölünmüş Görünüm: Video + PDF + Editör */}
            <div className="w-[32%] min-w-[260px] border-r border-[var(--border-color)] overflow-hidden">
              <VideoPlayerPanel source={session.videoSource} />
            </div>
            <div className="w-[33%] min-w-[260px] border-r border-[var(--border-color)] overflow-hidden">
              <PdfViewerPanel source={session.pdfSource} />
            </div>
            <div className="flex-1 min-w-[300px] overflow-hidden">
              <SmartNoteEditor sessionId={session.id} initialHtml={session.noteHtml} />
            </div>
          </>
        ) : (
          <>
            {/* Sol Panel: Senkronize Medya Görüntüleyici */}
            <div
              className="flex flex-col overflow-hidden border-r border-[var(--border-color)]"
              style={{ width: `${splitRatio}%` }}
            >
              {/* Üst Sekmeler: [Ders Videosu] ve [Ders Slaytı.pdf] */}
              <div className="flex items-center border-b border-[var(--border-color)] bg-[var(--bg-panel)] px-3">
                <button
                  type="button"
                  onClick={() => setActiveMediaTab("video")}
                  className={`inline-flex items-center gap-1.5 border-b-2 px-3 py-2 text-xs font-medium transition ${
                    activeMediaTab === "video"
                      ? "border-blue-500 text-blue-600 dark:text-blue-400"
                      : "border-transparent text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
                  }`}
                >
                  <Video className="h-3.5 w-3.5" />
                  {session.videoSource?.title || "Ders Videosu"}
                </button>
                <button
                  type="button"
                  onClick={() => setActiveMediaTab("pdf")}
                  className={`inline-flex items-center gap-1.5 border-b-2 px-3 py-2 text-xs font-medium transition ${
                    activeMediaTab === "pdf"
                      ? "border-purple-500 text-purple-600 dark:text-purple-400"
                      : "border-transparent text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
                  }`}
                >
                  <FileText className="h-3.5 w-3.5" />
                  {session.pdfSource?.title || "Ders Slaytı.pdf"}
                </button>
              </div>

              <div className="flex-1 overflow-hidden">
                {activeMediaTab === "video" ? (
                  <VideoPlayerPanel source={session.videoSource} />
                ) : (
                  <PdfViewerPanel source={session.pdfSource} />
                )}
              </div>
            </div>

            {/* Sürüklenebilir Ayırıcı (Resizer) */}
            <div
              onMouseDown={() => {
                draggingRef.current = true;
                document.body.style.cursor = "col-resize";
              }}
              className="w-1.5 cursor-col-resize bg-[var(--border-color)] hover:bg-indigo-500 transition-colors shrink-0"
              title="Genişliği ayarlamak için sürükleyin"
            />

            {/* Sağ Panel: Akıllı Blok Editör */}
            <div className="flex-1 overflow-hidden">
              <SmartNoteEditor sessionId={session.id} initialHtml={session.noteHtml} />
            </div>
          </>
        )}
      </div>

      <ExportModal open={exportOpen} onClose={() => setExportOpen(false)} />
      <AiAssistantModal open={aiOpen} onClose={() => setAiOpen(false)} />
    </div>
  );
}
