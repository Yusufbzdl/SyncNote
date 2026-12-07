"use client";

import React, { useEffect, useRef, useState } from "react";
import {
  Play,
  Pause,
  RotateCcw,
  RotateCw,
  Clock,
  Camera,
  Video as VideoIcon,
} from "lucide-react";
import { useStudioStore, VideoSource } from "@/store/useStudioStore";
import { extractYouTubeId, formatTimestamp } from "@/lib/format";
import { ImageCropModal } from "./ImageCropModal";

interface YTPlayer {
  playVideo: () => void;
  pauseVideo: () => void;
  seekTo: (seconds: number, allowSeekAhead: boolean) => void;
  getCurrentTime: () => number;
  getDuration: () => number;
  setPlaybackRate: (rate: number) => void;
  getPlayerState: () => number;
  destroy: () => void;
}

declare global {
  interface Window {
    YT?: {
      Player: new (
        el: HTMLElement | string,
        opts: {
          videoId: string;
          playerVars?: Record<string, number | string>;
          events?: {
            onReady?: (e: { target: YTPlayer }) => void;
            onStateChange?: (e: { data: number }) => void;
          };
        }
      ) => YTPlayer;
      PlayerState?: {
        PLAYING: number;
        PAUSED: number;
        ENDED: number;
      };
    };
    onYouTubeIframeAPIReady?: () => void;
  }
}

interface VideoPlayerPanelProps {
  source?: VideoSource;
}

const RATES = [1, 1.25, 1.5, 2];

export function VideoPlayerPanel({ source }: VideoPlayerPanelProps) {
  const {
    currentVideoTime,
    videoDuration,
    isPlaying,
    playbackRate,
    seekRequest,
    togglePlayNonce,
    rewind5sNonce,
    captureFrameNonce,
    setCurrentVideoTime,
    setVideoDuration,
    setIsPlaying,
    setPlaybackRate,
    triggerInsertTimestamp,
    insertMediaSnippet,
  } = useStudioStore();

  const videoRef = useRef<HTMLVideoElement | null>(null);
  const ytContainerRef = useRef<HTMLDivElement | null>(null);
  const ytPlayerRef = useRef<YTPlayer | null>(null);
  const [ytReady, setYtReady] = useState(false);
  const [capturedFrameUrl, setCapturedFrameUrl] = useState<string | null>(null);
  const [captureNotice, setCaptureNotice] = useState<string | null>(null);

  const youtubeId =
    source?.type === "youtube" ? extractYouTubeId(source.url) : null;

  // Initialize YouTube IFrame API
  useEffect(() => {
    if (!youtubeId || !ytContainerRef.current) return;

    let cancelled = false;
    setYtReady(false);

    const mountPlayer = () => {
      if (cancelled || !ytContainerRef.current || !window.YT?.Player) return;
      if (ytPlayerRef.current) {
        try {
          ytPlayerRef.current.destroy();
        } catch {
          // ignore
        }
        ytPlayerRef.current = null;
      }

      ytPlayerRef.current = new window.YT.Player(ytContainerRef.current, {
        videoId: youtubeId,
        playerVars: {
          rel: 0,
          modestbranding: 1,
          enablejsapi: 1,
        },
        events: {
          onReady: (e) => {
            if (cancelled) return;
            setYtReady(true);
            const dur = e.target.getDuration();
            if (dur) setVideoDuration(dur);
            const initialTime = useStudioStore.getState().currentVideoTime;
            if (initialTime > 0) {
              e.target.seekTo(initialTime, true);
              e.target.pauseVideo();
            }
          },
          onStateChange: (e) => {
            if (cancelled) return;
            const playing = e.data === 1;
            setIsPlaying(playing);
          },
        },
      });
    };

    if (window.YT?.Player) {
      mountPlayer();
    } else {
      const existingScript = document.querySelector(
        'script[src="https://www.youtube.com/iframe_api"]'
      );
      if (!existingScript) {
        const tag = document.createElement("script");
        tag.src = "https://www.youtube.com/iframe_api";
        document.body.appendChild(tag);
      }
      const prevReady = window.onYouTubeIframeAPIReady;
      window.onYouTubeIframeAPIReady = () => {
        if (prevReady) prevReady();
        mountPlayer();
      };
    }

    return () => {
      cancelled = true;
      if (ytPlayerRef.current) {
        try {
          ytPlayerRef.current.destroy();
        } catch {
          // ignore
        }
        ytPlayerRef.current = null;
      }
    };
  }, [youtubeId, setIsPlaying, setVideoDuration]);

  // Poll YouTube time while playing
  useEffect(() => {
    if (!youtubeId || !ytReady) return;
    const interval = setInterval(() => {
      const p = ytPlayerRef.current;
      if (!p) return;
      try {
        const t = p.getCurrentTime();
        if (typeof t === "number" && !Number.isNaN(t)) {
          setCurrentVideoTime(t);
        }
        const d = p.getDuration();
        if (typeof d === "number" && d > 0) {
          setVideoDuration(d);
        }
      } catch {
        // ignore
      }
    }, 350);
    return () => clearInterval(interval);
  }, [youtubeId, ytReady, setCurrentVideoTime, setVideoDuration]);

  // Handle seek requests from clickable [12:45] badges
  useEffect(() => {
    if (!seekRequest) return;
    if (youtubeId && ytPlayerRef.current && ytReady) {
      ytPlayerRef.current.seekTo(seekRequest.seconds, true);
      ytPlayerRef.current.playVideo();
      setIsPlaying(true);
    } else if (videoRef.current) {
      videoRef.current.currentTime = seekRequest.seconds;
      void videoRef.current.play();
      setIsPlaying(true);
    }
  }, [seekRequest, youtubeId, ytReady, setIsPlaying]);

  // Handle Play/Pause toggle (Alt+Space or button)
  const togglePlay = () => {
    if (youtubeId && ytPlayerRef.current && ytReady) {
      if (isPlaying) {
        ytPlayerRef.current.pauseVideo();
        setIsPlaying(false);
      } else {
        ytPlayerRef.current.playVideo();
        setIsPlaying(true);
      }
    } else if (videoRef.current) {
      if (videoRef.current.paused) {
        void videoRef.current.play();
        setIsPlaying(true);
      } else {
        videoRef.current.pause();
        setIsPlaying(false);
      }
    }
  };

  const seekBy = (delta: number) => {
    const next = Math.max(0, currentVideoTime + delta);
    setCurrentVideoTime(next);
    if (youtubeId && ytPlayerRef.current && ytReady) {
      ytPlayerRef.current.seekTo(next, true);
    } else if (videoRef.current) {
      videoRef.current.currentTime = next;
    }
  };

  useEffect(() => {
    if (togglePlayNonce === 0) return;
    togglePlay();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [togglePlayNonce]);

  useEffect(() => {
    if (rewind5sNonce === 0) return;
    seekBy(-5);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [rewind5sNonce]);

  const handleCaptureFrame = async () => {
    setCaptureNotice(null);

    if (!youtubeId && videoRef.current) {
      const video = videoRef.current;
      if (video.videoWidth === 0 || video.videoHeight === 0) {
        setCaptureNotice("Video henüz yüklenmedi.");
        return;
      }
      const canvas = document.createElement("canvas");
      canvas.width = video.videoWidth;
      canvas.height = video.videoHeight;
      const ctx = canvas.getContext("2d");
      if (!ctx) return;
      ctx.drawImage(video, 0, 0, canvas.width, canvas.height);
      setCapturedFrameUrl(canvas.toDataURL("image/png"));
      return;
    }

    // YouTube IFrame is cross-origin, so use tab/screen capture API for a single frame
    if (navigator.mediaDevices?.getDisplayMedia) {
      try {
        const stream = await navigator.mediaDevices.getDisplayMedia({
          video: true,
          audio: false,
        });
        const track = stream.getVideoTracks()[0];
        const tempVideo = document.createElement("video");
        tempVideo.srcObject = stream;
        tempVideo.muted = true;
        await tempVideo.play();

        const canvas = document.createElement("canvas");
        canvas.width = tempVideo.videoWidth || 1280;
        canvas.height = tempVideo.videoHeight || 720;
        const ctx = canvas.getContext("2d");
        ctx?.drawImage(tempVideo, 0, 0, canvas.width, canvas.height);

        track?.stop();
        stream.getTracks().forEach((t) => t.stop());
        setCapturedFrameUrl(canvas.toDataURL("image/png"));
      } catch {
        setCaptureNotice("YouTube karesi yakalama iptal edildi.");
      }
    } else {
      setCaptureNotice("Tarayıcınız sekme yakalamayı desteklemiyor.");
    }
  };

  useEffect(() => {
    if (captureFrameNonce === 0) return;
    void handleCaptureFrame();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [captureFrameNonce]);

  const handleRateChange = (rate: number) => {
    setPlaybackRate(rate);
    if (youtubeId && ytPlayerRef.current && ytReady) {
      ytPlayerRef.current.setPlaybackRate(rate);
    } else if (videoRef.current) {
      videoRef.current.playbackRate = rate;
    }
  };

  const handleScrub = (e: React.ChangeEvent<HTMLInputElement>) => {
    const target = Number(e.target.value);
    setCurrentVideoTime(target);
    if (youtubeId && ytPlayerRef.current && ytReady) {
      ytPlayerRef.current.seekTo(target, true);
    } else if (videoRef.current) {
      videoRef.current.currentTime = target;
    }
  };

  if (!source) {
    return (
      <div className="flex h-full flex-col items-center justify-center p-8 text-center text-sm text-[var(--text-secondary)]">
        <VideoIcon className="h-10 w-10 mb-3 opacity-40" />
        <p className="font-medium">Bu oturumda henüz video kaynağı yok.</p>
        <p className="text-xs mt-1">
          Kontrol Paneli üzerinden yeni oturum oluştururken YouTube linki veya MP4 ekleyebilirsiniz.
        </p>
      </div>
    );
  }

  return (
    <div className="flex h-full flex-col bg-slate-950 text-white">
      {/* Video Viewport */}
      <div className="relative flex-1 flex items-center justify-center overflow-hidden bg-black">
        {youtubeId ? (
          <div ref={ytContainerRef} className="h-full w-full" />
        ) : (
          <video
            ref={videoRef}
            src={source.url}
            className="h-full w-full object-contain"
            onTimeUpdate={(e) => setCurrentVideoTime(e.currentTarget.currentTime)}
            onLoadedMetadata={(e) => setVideoDuration(e.currentTarget.duration)}
            onPlay={() => setIsPlaying(true)}
            onPause={() => setIsPlaying(false)}
          />
        )}
      </div>

      {/* Action Bar right above player controls */}
      <div className="flex items-center justify-between border-t border-slate-800 bg-slate-900/95 px-4 py-2">
        <div className="flex items-center gap-2">
          <button
            type="button"
            onClick={triggerInsertTimestamp}
            className="inline-flex items-center gap-1.5 rounded-lg bg-blue-600 px-3 py-1.5 text-xs font-medium text-white hover:bg-blue-500 transition"
          >
            <Clock className="h-3.5 w-3.5" />+ Zaman Damgalı Not ({formatTimestamp(currentVideoTime)})
          </button>
          <button
            type="button"
            onClick={() => void handleCaptureFrame()}
            title="Video karesini yakala ve kırp (Alt + S)"
            className="inline-flex items-center gap-1.5 rounded-lg border border-slate-700 bg-slate-800 px-3 py-1.5 text-xs font-medium text-slate-200 hover:bg-slate-700 transition"
          >
            <Camera className="h-3.5 w-3.5 text-indigo-400" />
            Kareyi Kırp ve Ekle
          </button>
          {captureNotice && (
            <span className="text-[11px] text-amber-400">{captureNotice}</span>
          )}
        </div>
        <span className="text-xs text-slate-400 truncate max-w-[180px]">
          {source.title}
        </span>
      </div>

      {/* Custom Player Controls */}
      <div className="border-t border-slate-800 bg-slate-900 px-4 py-2.5 space-y-2">
        <input
          type="range"
          min={0}
          max={Math.max(videoDuration, 1)}
          value={Math.min(currentVideoTime, Math.max(videoDuration, 1))}
          onChange={handleScrub}
          className="w-full h-1.5 accent-indigo-500 cursor-pointer"
        />

        <div className="flex items-center justify-between text-xs">
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={togglePlay}
              className="rounded-lg bg-slate-800 p-1.5 hover:bg-slate-700 transition"
              title="Oynat / Duraklat (Alt + Space)"
            >
              {isPlaying ? <Pause className="h-4 w-4" /> : <Play className="h-4 w-4" />}
            </button>
            <button
              type="button"
              onClick={() => seekBy(-5)}
              className="inline-flex items-center gap-0.5 rounded-lg px-2 py-1 hover:bg-slate-800 text-slate-300"
              title="5 saniye geri (Alt + Sol Ok)"
            >
              <RotateCcw className="h-3.5 w-3.5" />
              5s
            </button>
            <button
              type="button"
              onClick={() => seekBy(5)}
              className="inline-flex items-center gap-0.5 rounded-lg px-2 py-1 hover:bg-slate-800 text-slate-300"
              title="5 saniye ileri"
            >
              5s
              <RotateCw className="h-3.5 w-3.5" />
            </button>
            <span className="ml-2 font-mono text-slate-300">
              {formatTimestamp(currentVideoTime)} / {formatTimestamp(videoDuration)}
            </span>
          </div>

          <div className="flex items-center gap-1">
            {RATES.map((rate) => (
              <button
                key={rate}
                type="button"
                onClick={() => handleRateChange(rate)}
                className={`rounded px-2 py-0.5 text-[11px] font-medium transition ${
                  playbackRate === rate
                    ? "bg-indigo-600 text-white"
                    : "text-slate-400 hover:bg-slate-800"
                }`}
              >
                {rate}x
              </button>
            ))}
          </div>
        </div>
      </div>

      <ImageCropModal
        open={Boolean(capturedFrameUrl)}
        imageUrl={capturedFrameUrl}
        title={`Video Karesi Kırp ([${formatTimestamp(currentVideoTime)}])`}
        onClose={() => setCapturedFrameUrl(null)}
        onConfirm={(croppedDataUrl) => {
          const ts = Math.floor(currentVideoTime);
          setCapturedFrameUrl(null);
          void insertMediaSnippet({
            src: croppedDataUrl,
            kind: "video-snapshot",
            timestampSec: ts,
          });
        }}
      />
    </div>
  );
}
