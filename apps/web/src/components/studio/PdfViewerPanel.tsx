"use client";

import React, { useEffect, useRef, useState } from "react";
import { Document, Page, pdfjs } from "react-pdf";
import "react-pdf/dist/Page/AnnotationLayer.css";
import "react-pdf/dist/Page/TextLayer.css";
import {
  ChevronLeft,
  ChevronRight,
  ZoomIn,
  ZoomOut,
  FileText,
  Crop,
  BookmarkPlus,
} from "lucide-react";
import { PdfRect, PdfSource, useStudioStore } from "@/store/useStudioStore";

pdfjs.GlobalWorkerOptions.workerSrc = `https://unpkg.com/pdfjs-dist@${pdfjs.version}/build/pdf.worker.min.mjs`;

interface PdfViewerPanelProps {
  source?: PdfSource;
}

interface DragBox {
  x: number;
  y: number;
  w: number;
  h: number;
}

export function PdfViewerPanel({ source }: PdfViewerPanelProps) {
  const {
    currentPdfPage,
    totalPdfPages,
    pdfScale,
    pdfJumpRequest,
    setCurrentPdfPage,
    setTotalPdfPages,
    setPdfScale,
    triggerInsertPdfRef,
    insertMediaSnippet,
  } = useStudioStore();

  const [pageInput, setPageInput] = useState(String(currentPdfPage));
  const [loadError, setLoadError] = useState<string | null>(null);
  const [cropMode, setCropMode] = useState(false);
  const [dragStart, setDragStart] = useState<{ x: number; y: number } | null>(null);
  const [dragBox, setDragBox] = useState<DragBox | null>(null);
  const [highlightRect, setHighlightRect] = useState<PdfRect | null>(null);

  const pageWrapperRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    setPageInput(String(currentPdfPage));
  }, [currentPdfPage]);

  useEffect(() => {
    if (!pdfJumpRequest) return;
    const bounded = Math.max(1, Math.min(totalPdfPages || 1, pdfJumpRequest.page));
    setCurrentPdfPage(bounded);
    if (pdfJumpRequest.rect) {
      setHighlightRect(pdfJumpRequest.rect);
      const timer = setTimeout(() => setHighlightRect(null), 2600);
      return () => clearTimeout(timer);
    }
  }, [pdfJumpRequest, totalPdfPages, setCurrentPdfPage]);

  if (!source) {
    return (
      <div className="flex h-full flex-col items-center justify-center p-8 text-center text-sm text-[var(--text-secondary)]">
        <FileText className="h-10 w-10 mb-3 opacity-40" />
        <p className="font-medium">Bu oturumda henüz PDF dokümanı yok.</p>
        <p className="text-xs mt-1">
          Yeni oturum oluştururken ders sunumunuzu PDF olarak ekleyebilirsiniz.
        </p>
      </div>
    );
  }

  const goToPage = (p: number) => {
    const bounded = Math.max(1, Math.min(totalPdfPages || 1, p));
    setCurrentPdfPage(bounded);
  };

  const handlePageSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const num = Number(pageInput);
    if (!Number.isNaN(num)) goToPage(num);
  };

  const getRelPoint = (e: React.MouseEvent<HTMLDivElement>) => {
    const rect = e.currentTarget.getBoundingClientRect();
    return {
      x: Math.max(0, Math.min(rect.width, e.clientX - rect.left)),
      y: Math.max(0, Math.min(rect.height, e.clientY - rect.top)),
    };
  };

  const handleCropMouseDown = (e: React.MouseEvent<HTMLDivElement>) => {
    if (!cropMode) return;
    const pt = getRelPoint(e);
    setDragStart(pt);
    setDragBox({ x: pt.x, y: pt.y, w: 0, h: 0 });
  };

  const handleCropMouseMove = (e: React.MouseEvent<HTMLDivElement>) => {
    if (!cropMode || !dragStart) return;
    const pt = getRelPoint(e);
    setDragBox({
      x: Math.min(dragStart.x, pt.x),
      y: Math.min(dragStart.y, pt.y),
      w: Math.abs(pt.x - dragStart.x),
      h: Math.abs(pt.y - dragStart.y),
    });
  };

  const handleCropMouseUp = async () => {
    if (!cropMode || !dragStart) return;
    const box = dragBox;
    setDragStart(null);
    setDragBox(null);

    if (!box || box.w < 12 || box.h < 12 || !pageWrapperRef.current) {
      return;
    }

    const canvas = pageWrapperRef.current.querySelector("canvas");
    if (!canvas) return;

    const wrapperRect = pageWrapperRef.current.getBoundingClientRect();
    const scaleX = canvas.width / wrapperRect.width;
    const scaleY = canvas.height / wrapperRect.height;

    const sx = Math.round(box.x * scaleX);
    const sy = Math.round(box.y * scaleY);
    const sw = Math.max(1, Math.round(box.w * scaleX));
    const sh = Math.max(1, Math.round(box.h * scaleY));

    const out = document.createElement("canvas");
    out.width = sw;
    out.height = sh;
    const ctx = out.getContext("2d");
    if (!ctx) return;

    try {
      ctx.drawImage(canvas, sx, sy, sw, sh, 0, 0, sw, sh);
      const dataUrl = out.toDataURL("image/png");
      const normalizedRect: PdfRect = {
        x: box.x / wrapperRect.width,
        y: box.y / wrapperRect.height,
        width: box.w / wrapperRect.width,
        height: box.h / wrapperRect.height,
      };

      setCropMode(false);
      await insertMediaSnippet({
        src: dataUrl,
        kind: "pdf-snippet",
        pdfPage: currentPdfPage,
        pdfRect: normalizedRect,
      });
    } catch {
      setCropMode(false);
    }
  };

  return (
    <div className="flex h-full flex-col bg-[var(--bg-app)]">
      {/* PDF Toolbar */}
      <div className="flex flex-wrap items-center justify-between gap-2 border-b border-[var(--border-color)] bg-[var(--bg-panel)] px-3 py-2">
        <div className="flex items-center gap-1.5">
          <button
            type="button"
            onClick={() => goToPage(currentPdfPage - 1)}
            disabled={currentPdfPage <= 1}
            className="rounded p-1 hover:bg-[var(--bg-subtle)] disabled:opacity-40"
          >
            <ChevronLeft className="h-4 w-4" />
          </button>
          <form onSubmit={handlePageSubmit} className="flex items-center gap-1 text-xs">
            <input
              type="text"
              value={pageInput}
              onChange={(e) => setPageInput(e.target.value)}
              className="w-10 rounded border border-[var(--border-color)] bg-[var(--bg-app)] px-1.5 py-0.5 text-center text-xs"
            />
            <span className="text-[var(--text-secondary)]">/ {totalPdfPages}</span>
          </form>
          <button
            type="button"
            onClick={() => goToPage(currentPdfPage + 1)}
            disabled={currentPdfPage >= totalPdfPages}
            className="rounded p-1 hover:bg-[var(--bg-subtle)] disabled:opacity-40"
          >
            <ChevronRight className="h-4 w-4" />
          </button>

          <div className="mx-1 h-4 w-px bg-[var(--border-color)]" />

          <button
            type="button"
            onClick={() => setPdfScale(pdfScale - 0.15)}
            className="rounded p-1 hover:bg-[var(--bg-subtle)]"
            title="Uzaklaştır"
          >
            <ZoomOut className="h-4 w-4" />
          </button>
          <span className="text-xs w-11 text-center text-[var(--text-secondary)]">
            {Math.round(pdfScale * 100)}%
          </span>
          <button
            type="button"
            onClick={() => setPdfScale(pdfScale + 0.15)}
            className="rounded p-1 hover:bg-[var(--bg-subtle)]"
            title="Yakınlaştır"
          >
            <ZoomIn className="h-4 w-4" />
          </button>
        </div>

        <div className="flex items-center gap-1.5">
          <button
            type="button"
            onClick={triggerInsertPdfRef}
            className="inline-flex items-center gap-1 rounded-lg bg-purple-600 px-2.5 py-1 text-xs font-medium text-white hover:bg-purple-500 transition"
          >
            <BookmarkPlus className="h-3.5 w-3.5" />
            [S. {currentPdfPage}] Ekle
          </button>
          <button
            type="button"
            onClick={() => setCropMode((v) => !v)}
            className={`inline-flex items-center gap-1 rounded-lg border px-2.5 py-1 text-xs font-medium transition ${
              cropMode
                ? "border-purple-500 bg-purple-600 text-white"
                : "border-[var(--border-color)] text-[var(--text-primary)] hover:bg-[var(--bg-subtle)]"
            }`}
            title="PDF üzerinde dikdörtgen alan seçip nota gönder"
          >
            <Crop className="h-3.5 w-3.5" />
            {cropMode ? "Alanı Çizin..." : "Alan Seç & Nota Gönder"}
          </button>
        </div>
      </div>

      {cropMode && (
        <div className="bg-purple-600/10 border-b border-purple-500/20 px-4 py-1.5 text-xs text-purple-600 dark:text-purple-300 flex items-center justify-between">
          <span>PDF üzerinde kırpmak istediğiniz grafik veya paragrafı sürükleyip seçin.</span>
          <button
            type="button"
            onClick={() => setCropMode(false)}
            className="font-semibold underline"
          >
            Vazgeç
          </button>
        </div>
      )}

      {/* PDF Canvas Area */}
      <div className="flex-1 overflow-auto flex justify-center p-4">
        {loadError ? (
          <div className="my-auto max-w-sm rounded-xl border border-red-500/20 bg-red-500/5 p-6 text-center text-xs text-red-500">
            <p className="font-semibold mb-1">PDF yüklenemedi</p>
            <p className="opacity-80">{loadError}</p>
          </div>
        ) : (
          <Document
            file={source.url}
            onLoadSuccess={({ numPages }) => {
              setLoadError(null);
              setTotalPdfPages(numPages);
            }}
            onLoadError={(err) => setLoadError(err.message)}
            loading={
              <div className="py-12 text-xs text-[var(--text-secondary)]">
                PDF yükleniyor...
              </div>
            }
          >
            <div ref={pageWrapperRef} className="relative inline-block">
              <Page
                pageNumber={currentPdfPage}
                scale={pdfScale}
                className="shadow-lg rounded overflow-hidden"
                renderTextLayer={!cropMode}
                renderAnnotationLayer={!cropMode}
              />

              {/* Highlight overlay when jumping from [S. X] badge */}
              {highlightRect && (
                <div
                  className="absolute pointer-events-none rounded border-2 border-purple-500 bg-purple-500/20 animate-pulse shadow-[0_0_20px_rgba(168,85,247,0.45)]"
                  style={{
                    left: `${highlightRect.x * 100}%`,
                    top: `${highlightRect.y * 100}%`,
                    width: `${highlightRect.width * 100}%`,
                    height: `${highlightRect.height * 100}%`,
                  }}
                />
              )}

              {/* Interactive crop overlay */}
              {cropMode && (
                <div
                  className="absolute inset-0 z-20 cursor-crosshair select-none bg-slate-950/10"
                  onMouseDown={handleCropMouseDown}
                  onMouseMove={handleCropMouseMove}
                  onMouseUp={handleCropMouseUp}
                >
                  {dragBox && dragBox.w > 4 && dragBox.h > 4 && (
                    <div
                      className="absolute border-2 border-purple-500 bg-purple-500/25 pointer-events-none"
                      style={{
                        left: dragBox.x,
                        top: dragBox.y,
                        width: dragBox.w,
                        height: dragBox.h,
                      }}
                    />
                  )}
                </div>
              )}
            </div>
          </Document>
        )}
      </div>
    </div>
  );
}
