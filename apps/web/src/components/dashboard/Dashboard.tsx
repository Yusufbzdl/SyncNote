"use client";

import React, { useEffect, useRef, useState } from "react";
import {
  Search,
  Folder,
  Clock,
  FileArchive,
  Plus,
  Play,
  FileText,
  Sun,
  Moon,
  BookOpen,
} from "lucide-react";
import { useStudioStore } from "@/store/useStudioStore";
import { formatTimestamp } from "@/lib/format";
import { NewSessionModal } from "./NewSessionModal";

export function Dashboard() {
  const {
    theme,
    toggleTheme,
    courses,
    sessions,
    exportedPdfs,
    searchQuery,
    setSearchQuery,
    selectedCourseId,
    setSelectedCourseId,
    openSession,
  } = useStudioStore();

  const [modalOpen, setModalOpen] = useState(false);
  const [activeNav, setActiveNav] = useState<"sessions" | "archive">("sessions");
  const searchInputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        searchInputRef.current?.focus();
      }
    };
    window.addEventListener("keydown", onKeyDown);
    return () => window.removeEventListener("keydown", onKeyDown);
  }, []);

  const filteredSessions = sessions.filter((s) => {
    const matchesCourse = !selectedCourseId || s.courseId === selectedCourseId;
    const matchesQuery =
      !searchQuery.trim() ||
      s.title.toLowerCase().includes(searchQuery.toLowerCase());
    return matchesCourse && matchesQuery;
  });

  return (
    <div className="flex h-screen overflow-hidden bg-[var(--bg-app)] text-[var(--text-primary)]">
      {/* Sol Kenar Çubuğu (Sidebar) */}
      <aside className="w-68 shrink-0 border-r border-[var(--border-color)] bg-[var(--bg-panel)] flex flex-col">
        <div className="flex items-center justify-between px-5 h-14 border-b border-[var(--border-color)]">
          <div className="flex items-center gap-2.5">
            <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-indigo-600 text-white font-bold text-sm">
              SN
            </div>
            <div>
              <span className="font-semibold text-sm tracking-tight">SyncNote Studio</span>
            </div>
          </div>
          <button
            onClick={toggleTheme}
            title="Tema Değiştir"
            className="rounded-lg p-1.5 text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
          >
            {theme === "light" ? <Moon className="h-4 w-4" /> : <Sun className="h-4 w-4" />}
          </button>
        </div>

        <div className="p-4">
          <div className="relative">
            <Search className="absolute left-3 top-2.5 h-4 w-4 text-[var(--text-secondary)]" />
            <input
              ref={searchInputRef}
              type="text"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Hızlı ara..."
              className="w-full rounded-lg border border-[var(--border-color)] bg-[var(--bg-app)] pl-9 pr-14 py-2 text-xs focus:border-indigo-500 focus:outline-none"
            />
            <kbd className="absolute right-2.5 top-2 rounded border border-[var(--border-color)] bg-[var(--bg-panel)] px-1.5 py-0.5 text-[10px] text-[var(--text-secondary)]">
              ⌘K
            </kbd>
          </div>
        </div>

        <nav className="flex-1 overflow-y-auto px-3 space-y-6">
          <div>
            <button
              onClick={() => {
                setActiveNav("sessions");
                setSelectedCourseId(null);
              }}
              className={`w-full flex items-center gap-2.5 rounded-lg px-3 py-2 text-sm font-medium transition ${
                activeNav === "sessions" && selectedCourseId === null
                  ? "bg-indigo-500/10 text-indigo-600 dark:text-indigo-400"
                  : "text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
              }`}
            >
              <Clock className="h-4 w-4" />
              Son Çalışmalar
            </button>
          </div>

          <div>
            <div className="px-3 mb-2 text-[11px] font-semibold uppercase tracking-wider text-[var(--text-secondary)]">
              Ders Klasörleri
            </div>
            <div className="space-y-1">
              {courses.map((course) => (
                <button
                  key={course.id}
                  onClick={() => {
                    setActiveNav("sessions");
                    setSelectedCourseId(
                      selectedCourseId === course.id ? null : course.id
                    );
                  }}
                  className={`w-full flex items-center gap-2.5 rounded-lg px-3 py-2 text-sm transition ${
                    activeNav === "sessions" && selectedCourseId === course.id
                      ? "bg-indigo-500/10 text-indigo-600 dark:text-indigo-400 font-medium"
                      : "text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
                  }`}
                >
                  <span
                    className="h-2.5 w-2.5 rounded-full shrink-0"
                    style={{ backgroundColor: course.colorHex }}
                  />
                  <span className="truncate">{course.title}</span>
                </button>
              ))}
            </div>
          </div>

          <div>
            <div className="px-3 mb-2 text-[11px] font-semibold uppercase tracking-wider text-[var(--text-secondary)]">
              Çıktılar
            </div>
            <button
              type="button"
              onClick={() => setActiveNav("archive")}
              className={`w-full flex items-center gap-2.5 rounded-lg px-3 py-2 text-sm transition ${
                activeNav === "archive"
                  ? "bg-indigo-500/10 text-indigo-600 dark:text-indigo-400 font-medium"
                  : "text-[var(--text-secondary)] hover:bg-[var(--bg-subtle)]"
              }`}
            >
              <FileArchive className="h-4 w-4" />
              <span>Derlenmiş PDF Arşivi</span>
              {exportedPdfs.length > 0 && (
                <span className="ml-auto text-[10px] rounded-full bg-indigo-500/15 px-1.5 py-0.5 text-indigo-600 dark:text-indigo-400 font-semibold">
                  {exportedPdfs.length}
                </span>
              )}
            </button>
          </div>
        </nav>
      </aside>

      {/* Ana İçerik */}
      <main className="flex-1 overflow-y-auto p-6 lg:p-10">
        <div className="mx-auto max-w-5xl space-y-8">
          {/* Üst Hızlı Başlatma Kartı */}
          <div className="rounded-2xl border border-indigo-500/20 bg-gradient-to-br from-indigo-600 to-violet-600 p-6 text-white shadow-lg flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
            <div className="space-y-1.5">
              <div className="inline-flex items-center gap-1.5 rounded-full bg-white/15 px-3 py-0.5 text-xs font-medium">
                <BookOpen className="h-3.5 w-3.5" />
                Çift Kaynaklı Stüdyo
              </div>
              <h1 className="text-2xl font-bold tracking-tight">
                Yeni Çalışma Oturumu Başlat
              </h1>
              <p className="text-sm text-indigo-100 max-w-xl">
                YouTube veya yerel MP4 videonuzu ders PDF&apos;inizle senkronize edin;
                zaman damgalı ve sayfa referanslı notlarınızı tek ekranda oluşturun.
              </p>
            </div>
            <button
              onClick={() => setModalOpen(true)}
              className="inline-flex items-center justify-center gap-2 rounded-xl bg-white px-5 py-3 text-sm font-semibold text-indigo-600 shadow-sm hover:bg-indigo-50 transition shrink-0"
            >
              <Plus className="h-4 w-4" />
              Oturum Oluştur
            </button>
          </div>

          {/* Orta Izgara (Grid) veya PDF Arşivi */}
          {activeNav === "archive" ? (
            <section className="space-y-4">
              <div className="flex items-center justify-between">
                <h2 className="text-base font-semibold">Derlenmiş PDF Arşivi</h2>
                <span className="text-xs text-[var(--text-secondary)]">
                  {exportedPdfs.length} çıktı
                </span>
              </div>
              {exportedPdfs.length === 0 ? (
                <div className="rounded-xl border border-dashed border-[var(--border-color)] p-12 text-center text-sm text-[var(--text-secondary)]">
                  Henüz derlenmiş PDF çıktınız yok. Bir çalışma oturumunda sağ üstten{" "}
                  <span className="font-semibold text-[var(--text-primary)]">
                    PDF Olarak Derle
                  </span>{" "}
                  butonunu kullanabilirsiniz.
                </div>
              ) : (
                <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                  {exportedPdfs.map((item) => (
                    <div
                      key={item.id}
                      onClick={() => openSession(item.sessionId)}
                      className="cursor-pointer rounded-xl border border-[var(--border-color)] bg-[var(--bg-panel)] p-5 hover:border-indigo-500/50 transition space-y-2"
                    >
                      <div className="flex items-center justify-between text-xs text-[var(--text-secondary)]">
                        <span className="rounded-full bg-indigo-500/10 px-2.5 py-0.5 font-medium text-indigo-600 dark:text-indigo-400">
                          {item.template === "CORNELL_NOTES"
                            ? "Cornell Metodu"
                            : item.template === "VISUAL_CARDS"
                            ? "Görsel Kartlar"
                            : "Akademik Minimal"}
                        </span>
                        <span>{item.createdAt}</span>
                      </div>
                      <h3 className="font-semibold text-sm">{item.sessionTitle}</h3>
                      <div className="text-xs text-[var(--text-secondary)]">
                        {item.courseTitle} · Paylaşım Kodu:{" "}
                        <code className="font-mono">{item.shareSlug}</code>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </section>
          ) : (
          <section className="space-y-4">
            <div className="flex items-center justify-between">
              <h2 className="text-base font-semibold">
                {selectedCourseId
                  ? courses.find((c) => c.id === selectedCourseId)?.title
                  : "Devam Eden Çalışma Oturumları"}
              </h2>
              <span className="text-xs text-[var(--text-secondary)]">
                {filteredSessions.length} oturum
              </span>
            </div>

            {filteredSessions.length === 0 ? (
              <div className="rounded-xl border border-dashed border-[var(--border-color)] p-12 text-center text-sm text-[var(--text-secondary)]">
                Aramanızla eşleşen çalışma oturumu bulunamadı.
              </div>
            ) : (
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                {filteredSessions.map((session) => {
                  const course = courses.find((c) => c.id === session.courseId);
                  const pdfProgress =
                    session.pdfSource && session.pdfSource.totalPages > 0
                      ? Math.round(
                          (session.lastPdfPage / session.pdfSource.totalPages) * 100
                        )
                      : 0;

                  return (
                    <div
                      key={session.id}
                      onClick={() => openSession(session.id)}
                      className="group cursor-pointer rounded-xl border border-[var(--border-color)] bg-[var(--bg-panel)] p-5 hover:border-indigo-500/50 hover:shadow-md transition flex flex-col justify-between gap-4"
                    >
                      <div className="space-y-2.5">
                        <div className="flex items-center justify-between gap-2">
                          {course && (
                            <span className="inline-flex items-center gap-1.5 rounded-full bg-[var(--bg-subtle)] px-2.5 py-0.5 text-[11px] font-medium">
                              <Folder
                                className="h-3 w-3"
                                style={{ color: course.colorHex }}
                              />
                              {course.title}
                            </span>
                          )}
                          <span className="text-[11px] text-[var(--text-secondary)]">
                            {session.updatedAt}
                          </span>
                        </div>
                        <h3 className="font-semibold text-base group-hover:text-indigo-600 dark:group-hover:text-indigo-400 transition">
                          {session.title}
                        </h3>
                      </div>

                      <div className="space-y-2.5 pt-2 border-t border-[var(--border-color)]">
                        <div className="flex items-center gap-3 text-xs text-[var(--text-secondary)]">
                          {session.videoSource && (
                            <span className="inline-flex items-center gap-1 text-blue-600 dark:text-blue-400 font-medium">
                              <Play className="h-3.5 w-3.5" />
                              {formatTimestamp(session.lastVideoTime)}
                            </span>
                          )}
                          {session.pdfSource && (
                            <span className="inline-flex items-center gap-1 text-purple-600 dark:text-purple-400 font-medium">
                              <FileText className="h-3.5 w-3.5" />
                              S. {session.lastPdfPage} / {session.pdfSource.totalPages}
                            </span>
                          )}
                        </div>

                        {session.pdfSource && (
                          <div className="h-1.5 w-full rounded-full bg-[var(--bg-subtle)] overflow-hidden">
                            <div
                              className="h-full rounded-full bg-indigo-600 transition-all"
                              style={{ width: `${pdfProgress}%` }}
                            />
                          </div>
                        )}
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </section>
          )}
        </div>
      </main>

      <NewSessionModal open={modalOpen} onClose={() => setModalOpen(false)} />
    </div>
  );
}
