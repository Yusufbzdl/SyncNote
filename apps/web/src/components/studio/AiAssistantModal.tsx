"use client";

import React, { useState } from "react";
import {
  X,
  Sparkles,
  Loader2,
  CheckCircle2,
  Plus,
  BookOpen,
  HelpCircle,
} from "lucide-react";
import { AiSynthesisPayload, useStudioStore } from "@/store/useStudioStore";
import { formatTimestamp } from "@/lib/format";

interface AiAssistantModalProps {
  open: boolean;
  onClose: () => void;
}

const SAMPLE_TRANSCRIPT = `[02:15] İkili arama ağacında sol alt ağaç her zaman kökten küçük elemanları içerir.
[07:40] Dengesiz bir ikili ağaçta arama karmaşıklığı en kötü durumda O(n) seviyesine düşer.
[12:45] AVL ağaçlarında denge faktörü {-1, 0, +1} aralığında tutulur ve rotasyonlarla korunur.`;

export function AiAssistantModal({ open, onClose }: AiAssistantModalProps) {
  const { sessions, activeSessionId, applyAiSynthesis } = useStudioStore();
  const session = sessions.find((s) => s.id === activeSessionId);

  const [transcriptText, setTranscriptText] = useState(SAMPLE_TRANSCRIPT);
  const [loading, setLoading] = useState(false);
  const [result, setResult] = useState<
    (AiSynthesisPayload & { provider?: string }) | null
  >(null);

  if (!open || !session) return null;

  const parseTranscript = (raw: string) => {
    return raw
      .split("\n")
      .map((line) => line.trim())
      .filter(Boolean)
      .map((line) => {
        const match = line.match(/^\[(\d{1,2}):(\d{2})\]\s*(.+)$/);
        if (match) {
          const mins = Number(match[1]);
          const secs = Number(match[2]);
          return { startSec: mins * 60 + secs, text: match[3] };
        }
        return { startSec: 0, text: line };
      });
  };

  const handleSynthesize = async () => {
    setLoading(true);
    const apiBase =
      process.env.NEXT_PUBLIC_API_URL || "http://localhost:4000";
    const transcript = parseTranscript(transcriptText);

    try {
      const res = await fetch(`${apiBase}/api/ai/synthesize`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          sessionTitle: session.title,
          noteHtml: session.noteHtml,
          transcript,
        }),
      });
      if (res.ok) {
        const data = (await res.json()) as AiSynthesisPayload & {
          provider?: string;
        };
        setResult(data);
        setLoading(false);
        return;
      }
    } catch {
      // Offline local synthesis fallback
    }

    const plain = session.noteHtml.replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
    setResult({
      summary: `${session.title} oturumu için ham notlarınız (${plain.slice(0, 120)}...) ve transkript segmentleri sentezlendi.`,
      missingTerms: transcript.slice(0, 2).map((seg) => ({
        term: "Transkript Pekiştirme",
        explanation: seg.text,
        timestampSec: seg.startSec,
      })),
      qaItems: [
        {
          question: `${session.title} oturumundaki temel kural nedir?`,
          answer:
            transcript[0]?.text ||
            "Temel kavramlar ve zaman/sayfa referanslı örnekler üzerinden açıklanır.",
        },
        {
          question: "En kötü durum (worst-case) performansını nasıl önleriz?",
          answer:
            transcript[1]?.text ||
            "Dengeleme veya uygun parametre seçimi ile performans korunur.",
        },
      ],
      provider: "offline-synthesizer",
    });
    setLoading(false);
  };

  const handleApply = () => {
    if (!result) return;
    applyAiSynthesis({
      summary: result.summary,
      missingTerms: result.missingTerms,
      qaItems: result.qaItems,
    });
    onClose();
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-slate-950/65 backdrop-blur-sm p-4">
      <div className="w-full max-w-2xl rounded-2xl border border-[var(--border-color)] bg-[var(--bg-panel)] shadow-2xl overflow-hidden flex flex-col max-h-[88vh]">
        <div className="flex items-center justify-between border-b border-[var(--border-color)] px-6 py-4">
          <div className="flex items-center gap-2">
            <Sparkles className="h-5 w-5 text-amber-500" />
            <h2 className="text-base font-semibold">
              AI Ders Asistanı — Sentez & Eksik Tamamlama
            </h2>
          </div>
          <button
            type="button"
            onClick={onClose}
            className="rounded-lg p-1 text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div className="flex-1 overflow-y-auto p-6 space-y-5 text-xs">
          <div className="space-y-2">
            <div className="flex items-center justify-between">
              <label className="font-semibold text-[var(--text-secondary)]">
                Video Transkripti (Zaman Damgalı)
              </label>
              <span className="text-[11px] text-[var(--text-secondary)]">
                Ham notlarınız bozulmadan karşılaştırılır
              </span>
            </div>
            <textarea
              rows={4}
              value={transcriptText}
              onChange={(e) => setTranscriptText(e.target.value)}
              className="w-full rounded-xl border border-[var(--border-color)] bg-[var(--bg-app)] p-3 font-mono text-xs focus:border-indigo-500 focus:outline-none"
            />
          </div>

          <div className="flex justify-end">
            <button
              type="button"
              onClick={() => void handleSynthesize()}
              disabled={loading}
              className="inline-flex items-center gap-2 rounded-lg bg-indigo-600 px-4 py-2 text-xs font-semibold text-white hover:bg-indigo-500 disabled:opacity-60 transition"
            >
              {loading ? (
                <Loader2 className="h-4 w-4 animate-spin" />
              ) : (
                <Sparkles className="h-4 w-4" />
              )}
              {loading ? "Sentezleniyor..." : "Analiz Et ve Sentezle"}
            </button>
          </div>

          {result && (
            <div className="space-y-4 border-t border-[var(--border-color)] pt-4">
              <div className="rounded-xl border border-indigo-500/25 bg-indigo-500/5 p-3.5 space-y-1">
                <div className="flex items-center gap-1.5 font-semibold text-indigo-600 dark:text-indigo-400">
                  <BookOpen className="h-3.5 w-3.5" />
                  Genel Özet
                </div>
                <p className="text-[var(--text-primary)] leading-relaxed">
                  {result.summary}
                </p>
              </div>

              {result.missingTerms.length > 0 && (
                <div className="space-y-2">
                  <div className="font-semibold text-[var(--text-secondary)]">
                    Eksik Kalan Terimler & Transkript Önerileri
                  </div>
                  {result.missingTerms.map((item, i) => (
                    <div
                      key={i}
                      className="rounded-lg border border-[var(--border-color)] bg-[var(--bg-app)] p-3 space-y-1"
                    >
                      <div className="flex items-center gap-2 font-semibold">
                        <span>{item.term}</span>
                        {typeof item.timestampSec === "number" && (
                          <span className="rounded bg-blue-500/15 px-1.5 py-0.5 text-[11px] text-blue-600 dark:text-blue-400">
                            [{formatTimestamp(item.timestampSec)}]
                          </span>
                        )}
                      </div>
                      <p className="text-[var(--text-secondary)]">
                        {item.explanation}
                      </p>
                    </div>
                  ))}
                </div>
              )}

              {result.qaItems.length > 0 && (
                <div className="space-y-2">
                  <div className="flex items-center gap-1.5 font-semibold text-amber-600 dark:text-amber-400">
                    <HelpCircle className="h-3.5 w-3.5" />
                    Üretilen Kendini Test Et Soruları ({result.qaItems.length})
                  </div>
                  {result.qaItems.map((qa, i) => (
                    <div
                      key={i}
                      className="rounded-lg border border-amber-500/25 bg-amber-500/5 p-3 space-y-1"
                    >
                      <div className="font-semibold">
                        S{i + 1}: {qa.question}
                      </div>
                      <div className="text-[var(--text-secondary)]">
                        Cevap: {qa.answer}
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          )}
        </div>

        <div className="flex items-center justify-between border-t border-[var(--border-color)] px-6 py-3.5">
          <span className="text-[11px] text-[var(--text-secondary)] flex items-center gap-1">
            <CheckCircle2 className="h-3.5 w-3.5 text-emerald-500" />
            Mevcut ham notlarınız silinmez
          </span>
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={onClose}
              className="rounded-lg px-4 py-1.5 text-xs font-medium text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
            >
              Kapat
            </button>
            <button
              type="button"
              disabled={!result}
              onClick={handleApply}
              className="inline-flex items-center gap-1.5 rounded-lg bg-emerald-600 px-4 py-1.5 text-xs font-medium text-white hover:bg-emerald-500 disabled:opacity-50 transition"
            >
              <Plus className="h-3.5 w-3.5" />
              Editöre Ekle
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
