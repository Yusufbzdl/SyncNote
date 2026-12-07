"use client";

import React, { useMemo, useRef, useState } from "react";
import {
  X,
  Download,
  Share2,
  Check,
  LayoutTemplate,
  Sparkles,
  FileText,
} from "lucide-react";
import { useStudioStore } from "@/store/useStudioStore";
import {
  compileStudyNoteHtml,
  ExportSettings,
  ExportTemplateId,
} from "@/lib/pdfCompiler";

interface ExportModalProps {
  open: boolean;
  onClose: () => void;
}

const TEMPLATES: Array<{
  id: ExportTemplateId;
  name: string;
  desc: string;
}> = [
  {
    id: "ACADEMIC_MINIMAL",
    name: "Akademik Minimal",
    desc: "Tek sütun, geniş kenar boşlukları, net tipografi.",
  },
  {
    id: "CORNELL_NOTES",
    name: "Cornell Metodu",
    desc: "Sol sütunda anahtar kavram & rozetler, sağda detaylı notlar.",
  },
  {
    id: "VISUAL_CARDS",
    name: "Görsel Kartlar",
    desc: "Kırpılan görsellerin ve diyagramların ön planda olduğu koyu kart düzeni.",
  },
];

const ACCENT_COLORS = [
  "#4F46E5",
  "#0EA5E9",
  "#10B981",
  "#8B5CF6",
  "#E11D48",
];

export function ExportModal({ open, onClose }: ExportModalProps) {
  const { courses, sessions, activeSessionId, recordExportedPdf } =
    useStudioStore();

  const iframeRef = useRef<HTMLIFrameElement | null>(null);
  const [copiedShare, setCopiedShare] = useState(false);

  const session = sessions.find((s) => s.id === activeSessionId);
  const course = courses.find((c) => c.id === session?.courseId);

  const [settings, setSettings] = useState<ExportSettings>({
    template: "ACADEMIC_MINIMAL",
    includeSummary: true,
    customSummary: "",
    showBadges: true,
    qaSeparatePage: false,
    fontSize: "standard",
    accentColor: course?.colorHex || "#4F46E5",
  });

  const compiledHtml = useMemo(() => {
    if (!session) return "";
    return compileStudyNoteHtml({
      courseTitle: course?.title || "Genel Ders",
      sessionTitle: session.title,
      dateLabel: new Date().toLocaleDateString("tr-TR", {
        day: "2-digit",
        month: "long",
        year: "numeric",
      }),
      noteHtml: session.noteHtml,
      settings,
    });
  }, [session, course, settings]);

  if (!open || !session) return null;

  const createSlug = () =>
    `${session.id}-${Math.random().toString(36).slice(2, 8)}`;

  const handleDownloadPdf = () => {
    recordExportedPdf({
      sessionId: session.id,
      sessionTitle: session.title,
      courseTitle: course?.title || "Genel Ders",
      template: settings.template,
      shareSlug: createSlug(),
      compiledHtml,
    });
    iframeRef.current?.contentWindow?.focus();
    iframeRef.current?.contentWindow?.print();
  };

  const handleShareLink = async () => {
    const slug = createSlug();
    recordExportedPdf({
      sessionId: session.id,
      sessionTitle: session.title,
      courseTitle: course?.title || "Genel Ders",
      template: settings.template,
      shareSlug: slug,
      compiledHtml,
    });

    const shareUrl = `${window.location.origin}/?share=${slug}`;
    try {
      await navigator.clipboard.writeText(shareUrl);
    } catch {
      // ignore clipboard errors
    }
    setCopiedShare(true);
    setTimeout(() => setCopiedShare(false), 2500);
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/70 backdrop-blur-sm p-3 sm:p-6">
      <div className="flex h-[90vh] w-full max-w-6xl overflow-hidden rounded-2xl border border-[var(--border-color)] bg-[var(--bg-panel)] shadow-2xl">
        {/* Sol Ayar Paneli (320px) */}
        <aside className="w-80 shrink-0 border-r border-[var(--border-color)] bg-[var(--bg-panel)] flex flex-col overflow-y-auto">
          <div className="flex items-center justify-between border-b border-[var(--border-color)] px-5 py-4">
            <div className="flex items-center gap-2">
              <FileText className="h-4 w-4 text-indigo-500" />
              <h2 className="text-sm font-semibold">PDF Derleme Stüdyosu</h2>
            </div>
            <button
              type="button"
              onClick={onClose}
              className="rounded-lg p-1 text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
            >
              <X className="h-4 w-4" />
            </button>
          </div>

          <div className="p-5 space-y-6 text-xs">
            {/* Şablon Seçimi */}
            <div className="space-y-2.5">
              <div className="flex items-center gap-1.5 font-semibold text-[var(--text-secondary)] uppercase tracking-wider text-[11px]">
                <LayoutTemplate className="h-3.5 w-3.5" />
                Tasarım Şablonu
              </div>
              <div className="space-y-2">
                {TEMPLATES.map((tpl) => (
                  <button
                    key={tpl.id}
                    type="button"
                    onClick={() =>
                      setSettings((s) => ({ ...s, template: tpl.id }))
                    }
                    className={`w-full rounded-xl border p-3 text-left transition ${
                      settings.template === tpl.id
                        ? "border-indigo-500 bg-indigo-500/10"
                        : "border-[var(--border-color)] hover:bg-[var(--bg-subtle)]"
                    }`}
                  >
                    <div className="font-semibold text-[var(--text-primary)]">
                      {tpl.name}
                    </div>
                    <div className="mt-0.5 text-[11px] text-[var(--text-secondary)]">
                      {tpl.desc}
                    </div>
                  </button>
                ))}
              </div>
            </div>

            {/* Yapı Ayarları */}
            <div className="space-y-3">
              <div className="flex items-center gap-1.5 font-semibold text-[var(--text-secondary)] uppercase tracking-wider text-[11px]">
                <Sparkles className="h-3.5 w-3.5" />
                Yapı Ayarları
              </div>

              <label className="flex items-center justify-between gap-2 cursor-pointer">
                <span>Üstte Genel Özet Kutusu</span>
                <input
                  type="checkbox"
                  checked={settings.includeSummary}
                  onChange={(e) =>
                    setSettings((s) => ({
                      ...s,
                      includeSummary: e.target.checked,
                    }))
                  }
                  className="accent-indigo-600 h-4 w-4"
                />
              </label>

              {settings.includeSummary && (
                <textarea
                  rows={3}
                  value={settings.customSummary}
                  onChange={(e) =>
                    setSettings((s) => ({
                      ...s,
                      customSummary: e.target.value,
                    }))
                  }
                  placeholder="Boş bırakılırsa notlarınızdan otomatik özet çıkarılır..."
                  className="w-full rounded-lg border border-[var(--border-color)] bg-[var(--bg-app)] p-2 text-xs focus:border-indigo-500 focus:outline-none resize-none"
                />
              )}

              <label className="flex items-center justify-between gap-2 cursor-pointer">
                <span>Zaman & Sayfa Rozetleri</span>
                <input
                  type="checkbox"
                  checked={settings.showBadges}
                  onChange={(e) =>
                    setSettings((s) => ({
                      ...s,
                      showBadges: e.target.checked,
                    }))
                  }
                  className="accent-indigo-600 h-4 w-4"
                />
              </label>

              <label className="flex items-center justify-between gap-2 cursor-pointer">
                <span>Soru & Cevap Ayrı Sayfa</span>
                <input
                  type="checkbox"
                  checked={settings.qaSeparatePage}
                  onChange={(e) =>
                    setSettings((s) => ({
                      ...s,
                      qaSeparatePage: e.target.checked,
                    }))
                  }
                  className="accent-indigo-600 h-4 w-4"
                />
              </label>
            </div>

            {/* Tipografi & Renk */}
            <div className="space-y-3">
              <div className="font-semibold text-[var(--text-secondary)] uppercase tracking-wider text-[11px]">
                Tipografi & Vurgu Rengi
              </div>

              <div className="grid grid-cols-2 gap-2">
                <button
                  type="button"
                  onClick={() =>
                    setSettings((s) => ({ ...s, fontSize: "compact" }))
                  }
                  className={`rounded-lg border py-1.5 font-medium ${
                    settings.fontSize === "compact"
                      ? "border-indigo-500 bg-indigo-500/10 text-indigo-600 dark:text-indigo-400"
                      : "border-[var(--border-color)] text-[var(--text-secondary)]"
                  }`}
                >
                  Kompakt
                </button>
                <button
                  type="button"
                  onClick={() =>
                    setSettings((s) => ({ ...s, fontSize: "standard" }))
                  }
                  className={`rounded-lg border py-1.5 font-medium ${
                    settings.fontSize === "standard"
                      ? "border-indigo-500 bg-indigo-500/10 text-indigo-600 dark:text-indigo-400"
                      : "border-[var(--border-color)] text-[var(--text-secondary)]"
                  }`}
                >
                  Standart
                </button>
              </div>

              <div className="flex items-center gap-2">
                {ACCENT_COLORS.map((color) => (
                  <button
                    key={color}
                    type="button"
                    onClick={() =>
                      setSettings((s) => ({ ...s, accentColor: color }))
                    }
                    className={`h-6 w-6 rounded-full transition ${
                      settings.accentColor === color
                        ? "ring-2 ring-offset-2 ring-indigo-500"
                        : ""
                    }`}
                    style={{ backgroundColor: color }}
                  />
                ))}
              </div>
            </div>
          </div>
        </aside>

        {/* Sağ Canlı A4 Önizleme Alanı */}
        <div className="flex-1 flex flex-col bg-slate-200 dark:bg-slate-900 overflow-hidden">
          <div className="flex items-center justify-between border-b border-[var(--border-color)] bg-[var(--bg-panel)] px-5 py-3">
            <span className="text-xs text-[var(--text-secondary)]">
              Canlı A4 Önizleme · Anlık güncellenir
            </span>
            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => void handleShareLink()}
                className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-color)] px-3 py-1.5 text-xs font-medium hover:bg-[var(--bg-subtle)] transition"
              >
                {copiedShare ? (
                  <>
                    <Check className="h-3.5 w-3.5 text-emerald-500" />
                    Link Kopyalandı
                  </>
                ) : (
                  <>
                    <Share2 className="h-3.5 w-3.5" />
                    Paylaşım Linki Oluştur
                  </>
                )}
              </button>
              <button
                type="button"
                onClick={handleDownloadPdf}
                className="inline-flex items-center gap-1.5 rounded-lg bg-indigo-600 px-4 py-1.5 text-xs font-medium text-white hover:bg-indigo-500 transition shadow-sm"
              >
                <Download className="h-3.5 w-3.5" />
                PDF İndir
              </button>
            </div>
          </div>

          <div className="flex-1 overflow-auto p-6 flex justify-center">
            <div className="w-full max-w-[794px] bg-white shadow-2xl rounded-sm overflow-hidden min-h-[1123px]">
              <iframe
                ref={iframeRef}
                title="A4 PDF Önizleme"
                srcDoc={compiledHtml}
                className="w-full h-full min-h-[1123px] border-0"
              />
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
