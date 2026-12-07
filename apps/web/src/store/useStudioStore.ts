"use client";

import { create } from "zustand";

export type LayoutMode = "video-note" | "pdf-note" | "triple";
export type ActiveMediaTab = "video" | "pdf";
export type ThemeMode = "light" | "dark";

export interface Course {
  id: string;
  title: string;
  colorHex: string;
}

export interface VideoSource {
  type: "youtube" | "upload";
  url: string;
  title: string;
  durationSec?: number;
}

export interface PdfSource {
  url: string;
  title: string;
  totalPages: number;
}

export interface ExportedPdfRecord {
  id: string;
  sessionId: string;
  sessionTitle: string;
  courseTitle: string;
  template: "ACADEMIC_MINIMAL" | "CORNELL_NOTES" | "VISUAL_CARDS";
  shareSlug: string;
  createdAt: string;
  compiledHtml: string;
}

export interface AiSynthesisPayload {
  summary: string;
  missingTerms: Array<{
    term: string;
    explanation: string;
    timestampSec?: number;
  }>;
  qaItems: Array<{ question: string; answer: string }>;
}

export interface StudySession {
  id: string;
  courseId: string;
  title: string;
  videoSource?: VideoSource;
  pdfSource?: PdfSource;
  lastVideoTime: number;
  lastPdfPage: number;
  noteHtml: string;
  updatedAt: string;
}

interface SeekRequest {
  seconds: number;
  nonce: number;
}

export interface PdfRect {
  /** Normalized 0..1 coordinates relative to PDF page dimensions */
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface PendingMediaSnippet {
  src: string;
  kind: "video-snapshot" | "pdf-snippet";
  timestampSec?: number;
  pdfPage?: number;
  pdfRect?: PdfRect;
  caption?: string;
}

interface PdfJumpRequest {
  page: number;
  rect?: PdfRect;
  nonce: number;
}

interface StudioState {
  theme: ThemeMode;
  toggleTheme: () => void;

  courses: Course[];
  sessions: StudySession[];
  exportedPdfs: ExportedPdfRecord[];
  activeSessionId: string | null;
  searchQuery: string;
  selectedCourseId: string | null;

  layoutMode: LayoutMode;
  activeMediaTab: ActiveMediaTab;
  splitRatio: number;

  // Live media states
  currentVideoTime: number;
  videoDuration: number;
  isPlaying: boolean;
  playbackRate: number;
  currentPdfPage: number;
  totalPdfPages: number;
  pdfScale: number;

  // Bidirectional sync triggers
  seekRequest: SeekRequest | null;
  pdfJumpRequest: PdfJumpRequest | null;
  pendingSnippet: { snippet: PendingMediaSnippet; nonce: number } | null;
  pendingAiPatch: { payload: AiSynthesisPayload; nonce: number } | null;
  togglePlayNonce: number;
  rewind5sNonce: number;
  insertTimestampNonce: number;
  insertPdfRefNonce: number;
  captureFrameNonce: number;
  syncStatus: "local" | "syncing" | "synced";

  // Actions
  setSearchQuery: (q: string) => void;
  setSelectedCourseId: (id: string | null) => void;
  openSession: (id: string) => void;
  closeSession: () => void;
  createSession: (payload: {
    courseId: string;
    title: string;
    videoUrl?: string;
    videoType?: "youtube" | "upload";
    videoTitle?: string;
    pdfUrl?: string;
    pdfTitle?: string;
  }) => string;
  updateSessionNotes: (sessionId: string, html: string) => void;
  recordExportedPdf: (payload: Omit<ExportedPdfRecord, "id" | "createdAt">) => ExportedPdfRecord;

  setLayoutMode: (mode: LayoutMode) => void;
  setActiveMediaTab: (tab: ActiveMediaTab) => void;
  setSplitRatio: (ratio: number) => void;

  setCurrentVideoTime: (sec: number) => void;
  setVideoDuration: (sec: number) => void;
  setIsPlaying: (playing: boolean) => void;
  setPlaybackRate: (rate: number) => void;
  setCurrentPdfPage: (page: number) => void;
  setTotalPdfPages: (pages: number) => void;
  setPdfScale: (scale: number) => void;

  seekToTimestamp: (seconds: number) => void;
  jumpToPdfPage: (page: number, rect?: PdfRect) => void;
  insertMediaSnippet: (snippet: PendingMediaSnippet) => Promise<void>;
  applyAiSynthesis: (payload: AiSynthesisPayload) => void;
  triggerTogglePlay: () => void;
  triggerRewind5s: () => void;
  triggerInsertTimestamp: () => void;
  triggerInsertPdfRef: () => void;
  triggerCaptureFrame: () => void;
}

const INITIAL_COURSES: Course[] = [
  { id: "c-1", title: "Veri Yapıları ve Algoritmalar", colorHex: "#4F46E5" },
  { id: "c-2", title: "Makine Öğrenmesi", colorHex: "#0EA5E9" },
  { id: "c-3", title: "İşletim Sistemleri", colorHex: "#10B981" },
];

const INITIAL_SESSIONS: StudySession[] = [
  {
    id: "s-1",
    courseId: "c-1",
    title: "Hafta 4: İkili Arama Ağaçları (BST) ve AVL Dengesi",
    videoSource: {
      type: "youtube",
      url: "https://www.youtube.com/watch?v=pYT9F8_LFTM",
      title: "BST & AVL Trees Lecture",
      durationSec: 2540,
    },
    pdfSource: {
      url: "https://mozilla.github.io/pdf.js/web/compressed.tracemonkey-pldi-09.pdf",
      title: "Ders_Slayti_Hafta4.pdf",
      totalPages: 14,
    },
    lastVideoTime: 765,
    lastPdfPage: 4,
    noteHtml: `
      <h2>İkili Arama Ağaçları (BST) Temelleri</h2>
      <p><span data-type="timestamp-node" data-seconds="142">[02:22]</span> Sol alt ağaçtaki tüm düğümler kök değerinden küçük, sağ alt ağaçtaki tüm düğümler ise kök değerinden büyüktür.</p>
      <p><span data-type="pdf-snippet-node" data-page="4">[S. 4]</span> Ortalama durumda arama ve ekleme karmaşıklığı O(log n) iken, dengesiz ağaçta en kötü durum O(n) olur.</p>
      <p><span data-type="timestamp-node" data-seconds="765">[12:45]</span> AVL ağaçlarında her düğüm için denge faktörü (sol yükseklik - sağ yükseklik) {-1, 0, +1} aralığında tutulur.</p>
    `,
    updatedAt: "Bugün, 14:20",
  },
  {
    id: "s-2",
    courseId: "c-2",
    title: "Gradient Descent ve Kayıp Fonksiyonları",
    videoSource: {
      type: "youtube",
      url: "https://www.youtube.com/watch?v=sDv4f4s2SB8",
      title: "Gradient Descent Step-by-Step",
      durationSec: 1800,
    },
    lastVideoTime: 410,
    lastPdfPage: 1,
    noteHtml: `
      <h2>Öğrenme Oranı (Learning Rate) Seçimi</h2>
      <p><span data-type="timestamp-node" data-seconds="215">[03:35]</span> Öğrenme oranı çok büyük seçilirse minimum nokta etrafında salınım yapar ve yakınsamaz.</p>
    `,
    updatedAt: "Dün, 19:45",
  },
];

export const useStudioStore = create<StudioState>((set, get) => ({
  theme: "light",
  toggleTheme: () =>
    set((s) => {
      const next = s.theme === "light" ? "dark" : "light";
      if (typeof document !== "undefined") {
        document.documentElement.classList.toggle("dark", next === "dark");
      }
      return { theme: next };
    }),

  courses: INITIAL_COURSES,
  sessions: INITIAL_SESSIONS,
  exportedPdfs: [],
  activeSessionId: null,
  searchQuery: "",
  selectedCourseId: null,

  layoutMode: "video-note",
  activeMediaTab: "video",
  splitRatio: 50,

  currentVideoTime: 0,
  videoDuration: 0,
  isPlaying: false,
  playbackRate: 1,
  currentPdfPage: 1,
  totalPdfPages: 1,
  pdfScale: 1.0,

  seekRequest: null,
  pdfJumpRequest: null,
  pendingSnippet: null,
  pendingAiPatch: null,
  togglePlayNonce: 0,
  rewind5sNonce: 0,
  insertTimestampNonce: 0,
  insertPdfRefNonce: 0,
  captureFrameNonce: 0,
  syncStatus: "local",

  setSearchQuery: (q) => set({ searchQuery: q }),
  setSelectedCourseId: (id) => set({ selectedCourseId: id }),

  openSession: (id) => {
    const session = get().sessions.find((s) => s.id === id);
    if (!session) return;
    set({
      activeSessionId: id,
      currentVideoTime: session.lastVideoTime,
      currentPdfPage: session.lastPdfPage,
      totalPdfPages: session.pdfSource?.totalPages ?? 1,
      activeMediaTab: session.videoSource ? "video" : "pdf",
      layoutMode: session.videoSource ? "video-note" : "pdf-note",
      isPlaying: false,
    });
  },

  closeSession: () => set({ activeSessionId: null, isPlaying: false }),

  createSession: (payload) => {
    const id = `s-${Date.now()}`;
    const newSession: StudySession = {
      id,
      courseId: payload.courseId,
      title: payload.title.trim() || "Yeni Çalışma Oturumu",
      videoSource: payload.videoUrl
        ? {
            type: payload.videoType ?? "youtube",
            url: payload.videoUrl,
            title: payload.videoTitle || "Ders Videosu",
          }
        : undefined,
      pdfSource: payload.pdfUrl
        ? {
            url: payload.pdfUrl,
            title: payload.pdfTitle || "Ders_Dokumani.pdf",
            totalPages: 1,
          }
        : undefined,
      lastVideoTime: 0,
      lastPdfPage: 1,
      noteHtml: `<h2>${payload.title.trim() || "Ders Notları"}</h2><p></p>`,
      updatedAt: "Az önce",
    };

    set((s) => ({
      sessions: [newSession, ...s.sessions],
    }));

    get().openSession(id);
    return id;
  },

  updateSessionNotes: (sessionId, html) => {
    set((s) => ({
      sessions: s.sessions.map((sess) =>
        sess.id === sessionId
          ? {
              ...sess,
              noteHtml: html,
              lastVideoTime: s.currentVideoTime,
              lastPdfPage: s.currentPdfPage,
              updatedAt: "Az önce",
            }
          : sess
      ),
    }));

    const apiBase =
      process.env.NEXT_PUBLIC_API_URL || "http://localhost:4000";
    const state = get();
    const session = state.sessions.find((s) => s.id === sessionId);
    if (!session || typeof fetch === "undefined") return;

    set({ syncStatus: "syncing" });
    fetch(`${apiBase}/api/sessions/${encodeURIComponent(sessionId)}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        title: session.title,
        noteHtml: html,
        lastVideoTime: state.currentVideoTime,
        lastPdfPage: state.currentPdfPage,
      }),
    })
      .then((res) => {
        set({ syncStatus: res.ok ? "synced" : "local" });
      })
      .catch(() => {
        set({ syncStatus: "local" });
      });
  },

  recordExportedPdf: (payload) => {
    const record: ExportedPdfRecord = {
      ...payload,
      id: `exp-${Date.now()}`,
      createdAt: "Az önce",
    };
    set((s) => ({
      exportedPdfs: [record, ...s.exportedPdfs],
    }));

    const apiBase =
      process.env.NEXT_PUBLIC_API_URL || "http://localhost:4000";
    if (typeof fetch !== "undefined") {
      fetch(`${apiBase}/api/exports`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          sessionId: payload.sessionId,
          template: payload.template,
          shareSlug: payload.shareSlug,
          html: payload.compiledHtml,
        }),
      }).catch(() => {
        // Keep local archive record when API is offline
      });
    }
    return record;
  },

  setLayoutMode: (mode) => {
    if (mode === "video-note") set({ layoutMode: mode, activeMediaTab: "video" });
    else if (mode === "pdf-note") set({ layoutMode: mode, activeMediaTab: "pdf" });
    else set({ layoutMode: mode });
  },

  setActiveMediaTab: (tab) =>
    set((s) => ({
      activeMediaTab: tab,
      layoutMode: s.layoutMode === "triple" ? "triple" : tab === "video" ? "video-note" : "pdf-note",
    })),

  setSplitRatio: (ratio) => set({ splitRatio: Math.min(75, Math.max(25, ratio)) }),

  setCurrentVideoTime: (sec) => set({ currentVideoTime: sec }),
  setVideoDuration: (sec) => set({ videoDuration: sec }),
  setIsPlaying: (playing) => set({ isPlaying: playing }),
  setPlaybackRate: (rate) => set({ playbackRate: rate }),
  setCurrentPdfPage: (page) => set({ currentPdfPage: page }),
  setTotalPdfPages: (pages) => set({ totalPdfPages: pages }),
  setPdfScale: (scale) => set({ pdfScale: Math.min(2.0, Math.max(0.6, scale)) }),

  seekToTimestamp: (seconds) =>
    set((s) => ({
      currentVideoTime: seconds,
      seekRequest: { seconds, nonce: Date.now() },
      activeMediaTab: "video",
      layoutMode: s.layoutMode === "pdf-note" ? "video-note" : s.layoutMode,
    })),

  jumpToPdfPage: (page, rect) =>
    set((s) => ({
      currentPdfPage: page,
      pdfJumpRequest: { page, rect, nonce: Date.now() },
      activeMediaTab: "pdf",
      layoutMode: s.layoutMode === "video-note" ? "pdf-note" : s.layoutMode,
    })),

  insertMediaSnippet: async (snippet) => {
    let finalSrc = snippet.src;
    const apiBase =
      process.env.NEXT_PUBLIC_API_URL || "http://localhost:4000";

    if (snippet.src.startsWith("data:image/")) {
      try {
        const res = await fetch(`${apiBase}/api/uploads`, {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            dataUrl: snippet.src,
            kind: snippet.kind,
          }),
        });
        if (res.ok) {
          const data = (await res.json()) as { url?: string };
          if (data.url) {
            finalSrc = data.url.startsWith("http")
              ? data.url
              : `${apiBase}${data.url}`;
          }
        }
      } catch {
        // Fallback to local data URL when API is offline
      }
    }

    set({
      pendingSnippet: {
        snippet: { ...snippet, src: finalSrc },
        nonce: Date.now(),
      },
    });
  },

  applyAiSynthesis: (payload) =>
    set({
      pendingAiPatch: { payload, nonce: Date.now() },
    }),

  triggerTogglePlay: () => set((s) => ({ togglePlayNonce: s.togglePlayNonce + 1 })),
  triggerRewind5s: () => set((s) => ({ rewind5sNonce: s.rewind5sNonce + 1 })),
  triggerInsertTimestamp: () => set((s) => ({ insertTimestampNonce: s.insertTimestampNonce + 1 })),
  triggerInsertPdfRef: () => set((s) => ({ insertPdfRefNonce: s.insertPdfRefNonce + 1 })),
  triggerCaptureFrame: () => set((s) => ({ captureFrameNonce: s.captureFrameNonce + 1 })),
}));
