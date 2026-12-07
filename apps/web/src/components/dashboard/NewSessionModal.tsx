"use client";

import React, { useState } from "react";
import { X, Youtube, Upload, FileText, Sparkles } from "lucide-react";
import { useStudioStore } from "@/store/useStudioStore";

interface NewSessionModalProps {
  open: boolean;
  onClose: () => void;
}

export function NewSessionModal({ open, onClose }: NewSessionModalProps) {
  const { courses, createSession } = useStudioStore();
  const [title, setTitle] = useState("");
  const [courseId, setCourseId] = useState(courses[0]?.id ?? "c-1");
  const [videoMode, setVideoMode] = useState<"youtube" | "upload">("youtube");
  const [youtubeUrl, setYoutubeUrl] = useState("");
  const [videoFile, setVideoFile] = useState<{ url: string; name: string } | null>(null);
  const [pdfFile, setPdfFile] = useState<{ url: string; name: string } | null>(null);

  if (!open) return null;

  const handleVideoUpload = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const url = URL.createObjectURL(file);
    setVideoFile({ url, name: file.name });
  };

  const handlePdfUpload = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const url = URL.createObjectURL(file);
    setPdfFile({ url, name: file.name });
  };

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    createSession({
      courseId,
      title: title || "Yeni Çalışma Oturumu",
      videoType: videoMode,
      videoUrl: videoMode === "youtube" ? youtubeUrl.trim() || undefined : videoFile?.url,
      videoTitle: videoMode === "youtube" ? "YouTube Ders Videosu" : videoFile?.name,
      pdfUrl: pdfFile?.url,
      pdfTitle: pdfFile?.name,
    });
    setTitle("");
    setYoutubeUrl("");
    setVideoFile(null);
    setPdfFile(null);
    onClose();
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/60 backdrop-blur-sm p-4">
      <div className="w-full max-w-xl rounded-2xl border border-[var(--border-color)] bg-[var(--bg-panel)] shadow-2xl overflow-hidden">
        <div className="flex items-center justify-between border-b border-[var(--border-color)] px-6 py-4">
          <div className="flex items-center gap-2">
            <Sparkles className="h-5 w-5 text-indigo-500" />
            <h2 className="text-lg font-semibold">Yeni Çalışma Oturumu Başlat</h2>
          </div>
          <button
            onClick={onClose}
            className="rounded-lg p-1.5 text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        <form onSubmit={handleSubmit} className="p-6 space-y-5">
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div>
              <label className="block text-xs font-medium text-[var(--text-secondary)] mb-1.5">
                Oturum Başlığı
              </label>
              <input
                type="text"
                required
                value={title}
                onChange={(e) => setTitle(e.target.value)}
                placeholder="Örn: Hafta 5 — Dinamik Programlama"
                className="w-full rounded-lg border border-[var(--border-color)] bg-[var(--bg-app)] px-3 py-2 text-sm focus:border-indigo-500 focus:outline-none"
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-[var(--text-secondary)] mb-1.5">
                Ders Klasörü
              </label>
              <select
                value={courseId}
                onChange={(e) => setCourseId(e.target.value)}
                className="w-full rounded-lg border border-[var(--border-color)] bg-[var(--bg-app)] px-3 py-2 text-sm focus:border-indigo-500 focus:outline-none"
              >
                {courses.map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.title}
                  </option>
                ))}
              </select>
            </div>
          </div>

          <div className="space-y-2.5">
            <div className="flex items-center justify-between">
              <label className="text-xs font-medium text-[var(--text-secondary)]">
                Video Kaynağı (İsteğe Bağlı)
              </label>
              <div className="inline-flex rounded-lg border border-[var(--border-color)] bg-[var(--bg-app)] p-0.5 text-xs">
                <button
                  type="button"
                  onClick={() => setVideoMode("youtube")}
                  className={`flex items-center gap-1 rounded-md px-2.5 py-1 transition ${
                    videoMode === "youtube"
                      ? "bg-indigo-600 text-white"
                      : "text-[var(--text-secondary)]"
                  }`}
                >
                  <Youtube className="h-3.5 w-3.5" />
                  YouTube Linki
                </button>
                <button
                  type="button"
                  onClick={() => setVideoMode("upload")}
                  className={`flex items-center gap-1 rounded-md px-2.5 py-1 transition ${
                    videoMode === "upload"
                      ? "bg-indigo-600 text-white"
                      : "text-[var(--text-secondary)]"
                  }`}
                >
                  <Upload className="h-3.5 w-3.5" />
                  MP4 Yükle
                </button>
              </div>
            </div>

            {videoMode === "youtube" ? (
              <input
                type="url"
                value={youtubeUrl}
                onChange={(e) => setYoutubeUrl(e.target.value)}
                placeholder="https://www.youtube.com/watch?v=..."
                className="w-full rounded-lg border border-[var(--border-color)] bg-[var(--bg-app)] px-3 py-2 text-sm focus:border-indigo-500 focus:outline-none"
              />
            ) : (
              <label className="flex cursor-pointer items-center justify-between rounded-lg border border-dashed border-[var(--border-color)] bg-[var(--bg-app)] px-4 py-3 text-sm hover:border-indigo-500 transition">
                <span className="truncate text-[var(--text-secondary)]">
                  {videoFile ? videoFile.name : "Bilgisayardan MP4 / WebM video seçin..."}
                </span>
                <span className="rounded-md bg-indigo-500/10 px-2.5 py-1 text-xs font-medium text-indigo-500">
                  Dosya Seç
                </span>
                <input
                  type="file"
                  accept="video/mp4,video/webm,video/*"
                  onChange={handleVideoUpload}
                  className="hidden"
                />
              </label>
            )}
          </div>

          <div className="space-y-2">
            <label className="block text-xs font-medium text-[var(--text-secondary)]">
              Ders PDF Sunumu (İsteğe Bağlı)
            </label>
            <label className="flex cursor-pointer items-center justify-between rounded-lg border border-dashed border-[var(--border-color)] bg-[var(--bg-app)] px-4 py-4 text-sm hover:border-indigo-500 transition">
              <div className="flex items-center gap-2.5 truncate">
                <FileText className="h-5 w-5 text-purple-500 shrink-0" />
                <span className="truncate text-[var(--text-secondary)]">
                  {pdfFile ? pdfFile.name : "Ders PDF'ini seçin veya buraya bırakın"}
                </span>
              </div>
              <span className="rounded-md bg-purple-500/10 px-2.5 py-1 text-xs font-medium text-purple-500 shrink-0">
                PDF Seç
              </span>
              <input
                type="file"
                accept="application/pdf"
                onChange={handlePdfUpload}
                className="hidden"
              />
            </label>
          </div>

          <div className="flex items-center justify-end gap-2.5 pt-2 border-t border-[var(--border-color)]">
            <button
              type="button"
              onClick={onClose}
              className="rounded-lg px-4 py-2 text-sm font-medium text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
            >
              İptal
            </button>
            <button
              type="submit"
              className="rounded-lg bg-indigo-600 px-5 py-2 text-sm font-medium text-white hover:bg-indigo-700 transition shadow-sm"
            >
              Stüdyoda Aç
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
