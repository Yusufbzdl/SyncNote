"use client";

import React, { useRef, useState } from "react";
import { X, Check, Crop } from "lucide-react";

interface ImageCropModalProps {
  open: boolean;
  imageUrl: string | null;
  title?: string;
  onClose: () => void;
  onConfirm: (croppedDataUrl: string) => void;
}

interface SelectionBox {
  x: number;
  y: number;
  w: number;
  h: number;
}

export function ImageCropModal({
  open,
  imageUrl,
  title = "Kareyi Kırp ve Nota Ekle",
  onClose,
  onConfirm,
}: ImageCropModalProps) {
  const imgRef = useRef<HTMLImageElement | null>(null);
  const [dragStart, setDragStart] = useState<{ x: number; y: number } | null>(null);
  const [selection, setSelection] = useState<SelectionBox | null>(null);

  if (!open || !imageUrl) return null;

  const getRelativePoint = (e: React.MouseEvent<HTMLDivElement>) => {
    const rect = e.currentTarget.getBoundingClientRect();
    return {
      x: Math.max(0, Math.min(rect.width, e.clientX - rect.left)),
      y: Math.max(0, Math.min(rect.height, e.clientY - rect.top)),
    };
  };

  const handleMouseDown = (e: React.MouseEvent<HTMLDivElement>) => {
    const pt = getRelativePoint(e);
    setDragStart(pt);
    setSelection({ x: pt.x, y: pt.y, w: 0, h: 0 });
  };

  const handleMouseMove = (e: React.MouseEvent<HTMLDivElement>) => {
    if (!dragStart) return;
    const pt = getRelativePoint(e);
    setSelection({
      x: Math.min(dragStart.x, pt.x),
      y: Math.min(dragStart.y, pt.y),
      w: Math.abs(pt.x - dragStart.x),
      h: Math.abs(pt.y - dragStart.y),
    });
  };

  const handleMouseUp = () => {
    setDragStart(null);
  };

  const handleConfirmCrop = () => {
    const img = imgRef.current;
    if (!img) return;

    // If no region selected (or tiny click), insert the full frame
    if (!selection || selection.w < 12 || selection.h < 12) {
      onConfirm(imageUrl);
      setSelection(null);
      return;
    }

    const scaleX = img.naturalWidth / img.clientWidth;
    const scaleY = img.naturalHeight / img.clientHeight;

    const sx = Math.round(selection.x * scaleX);
    const sy = Math.round(selection.y * scaleY);
    const sw = Math.max(1, Math.round(selection.w * scaleX));
    const sh = Math.max(1, Math.round(selection.h * scaleY));

    const canvas = document.createElement("canvas");
    canvas.width = sw;
    canvas.height = sh;
    const ctx = canvas.getContext("2d");
    if (!ctx) return;

    ctx.drawImage(img, sx, sy, sw, sh, 0, 0, sw, sh);
    onConfirm(canvas.toDataURL("image/png"));
    setSelection(null);
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/75 backdrop-blur-sm p-4">
      <div className="w-full max-w-3xl rounded-2xl border border-[var(--border-color)] bg-[var(--bg-panel)] shadow-2xl overflow-hidden">
        <div className="flex items-center justify-between border-b border-[var(--border-color)] px-5 py-3.5">
          <div className="flex items-center gap-2">
            <Crop className="h-4 w-4 text-indigo-500" />
            <h3 className="text-sm font-semibold">{title}</h3>
          </div>
          <button
            type="button"
            onClick={() => {
              setSelection(null);
              onClose();
            }}
            className="rounded-lg p-1 text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div className="p-4 bg-slate-950/90 flex flex-col items-center justify-center">
          <p className="mb-3 text-xs text-slate-300">
            Belirli bir bölgeyi kırpmak için görsel üzerinde sürükleyin veya doğrudan{" "}
            <span className="font-semibold text-white">Tam Kareyi Ekle</span> butonuna basın.
          </p>

          <div
            className="relative inline-block select-none cursor-crosshair overflow-hidden rounded-lg"
            onMouseDown={handleMouseDown}
            onMouseMove={handleMouseMove}
            onMouseUp={handleMouseUp}
            onMouseLeave={handleMouseUp}
          >
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img
              ref={imgRef}
              src={imageUrl}
              alt="Yakalanan video karesi"
              draggable={false}
              className="max-h-[60vh] w-auto block"
            />
            {selection && selection.w > 4 && selection.h > 4 && (
              <div
                className="absolute border-2 border-indigo-400 bg-indigo-500/20 pointer-events-none"
                style={{
                  left: selection.x,
                  top: selection.y,
                  width: selection.w,
                  height: selection.h,
                }}
              />
            )}
          </div>
        </div>

        <div className="flex items-center justify-between border-t border-[var(--border-color)] px-5 py-3">
          <button
            type="button"
            onClick={() => setSelection(null)}
            className="text-xs text-[var(--text-secondary)] hover:text-[var(--text-primary)]"
          >
            Seçimi Temizle
          </button>
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => {
                setSelection(null);
                onClose();
              }}
              className="rounded-lg px-4 py-1.5 text-xs font-medium text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
            >
              İptal
            </button>
            <button
              type="button"
              onClick={handleConfirmCrop}
              className="inline-flex items-center gap-1.5 rounded-lg bg-indigo-600 px-4 py-1.5 text-xs font-medium text-white hover:bg-indigo-500 transition"
            >
              <Check className="h-3.5 w-3.5" />
              {selection && selection.w >= 12 ? "Seçili Alanı Ekle" : "Tam Kareyi Ekle"}
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
