import Fastify from "fastify";
import cors from "@fastify/cors";
import { PrismaClient } from "@prisma/client";
import fs from "node:fs/promises";
import path from "node:path";
import crypto from "node:crypto";

const app = Fastify({ logger: true, bodyLimit: 15 * 1024 * 1024 });

await app.register(cors, {
  origin: true,
});

const UPLOAD_DIR = path.resolve(process.cwd(), "uploads");
await fs.mkdir(UPLOAD_DIR, { recursive: true });

// Initialize Prisma only if DATABASE_URL is configured; otherwise keep in-memory fallback
const prisma = process.env.DATABASE_URL ? new PrismaClient() : null;

interface MemorySession {
  id: string;
  title: string;
  noteHtml: string;
  lastVideoTime: number;
  lastPdfPage: number;
  updatedAt: string;
}

const memorySessions = new Map<string, MemorySession>();

interface MemoryExport {
  id: string;
  sessionId: string;
  template: string;
  shareSlug: string;
  fileUrl: string;
  createdAt: string;
}

const memoryExports: MemoryExport[] = [];

interface MemoryUser {
  id: string;
  email: string;
  name: string;
  provider: "google" | "apple";
  updatedAt: string;
}

const memoryUsers = new Map<string, MemoryUser>();
const memoryBackups = new Map<string, Record<string, unknown>>();

app.get("/health", async () => {
  return {
    status: "ok",
    service: "syncnote-api",
    database: prisma ? "postgresql" : "in-memory-fallback",
  };
});

/**
 * Upload a cropped video frame or PDF snippet image (base64 data URL).
 * Stores locally in ./uploads for dev; ready to swap with S3/R2 PutObject.
 */
app.post<{
  Body: { dataUrl?: string; kind?: string };
}>("/api/uploads", async (request, reply) => {
  const { dataUrl, kind } = request.body ?? {};
  if (!dataUrl || typeof dataUrl !== "string") {
    return reply.code(400).send({ error: "dataUrl is required" });
  }

  const match = dataUrl.match(/^data:image\/(png|jpeg|jpg|webp);base64,(.+)$/);
  if (!match) {
    return reply.code(400).send({ error: "Invalid image data URL" });
  }

  const ext = match[1] === "jpeg" ? "jpg" : match[1];
  const buffer = Buffer.from(match[2], "base64");
  const safeKind = kind === "pdf-snippet" ? "pdf" : "video";
  const filename = `${safeKind}-${crypto.randomUUID()}.${ext}`;
  const targetPath = path.join(UPLOAD_DIR, filename);

  await fs.writeFile(targetPath, buffer);

  return {
    url: `/uploads/${filename}`,
    size: buffer.length,
    storage: "local",
  };
});

app.get<{ Params: { filename: string } }>(
  "/uploads/:filename",
  async (request, reply) => {
    const safeName = path.basename(request.params.filename);
    const filePath = path.join(UPLOAD_DIR, safeName);

    try {
      const data = await fs.readFile(filePath);
      const ext = path.extname(safeName).toLowerCase();
      const mime =
        ext === ".jpg" || ext === ".jpeg"
          ? "image/jpeg"
          : ext === ".webp"
          ? "image/webp"
          : "image/png";
      return reply.type(mime).send(data);
    } catch {
      return reply.code(404).send({ error: "File not found" });
    }
  }
);

app.get("/api/sessions", async () => {
  if (prisma) {
    const rows = await prisma.studySession.findMany({
      orderBy: { updatedAt: "desc" },
      include: { mediaSources: true, course: true },
    });
    return { sessions: rows };
  }
  return { sessions: Array.from(memorySessions.values()) };
});

app.patch<{
  Params: { id: string };
  Body: {
    title?: string;
    noteHtml?: string;
    lastVideoTime?: number;
    lastPdfPage?: number;
  };
}>("/api/sessions/:id", async (request) => {
  const { id } = request.params;
  const { title, noteHtml, lastVideoTime, lastPdfPage } = request.body ?? {};

  if (prisma) {
    const existing = await prisma.studySession.findUnique({ where: { id } });
    if (existing) {
      const updated = await prisma.studySession.update({
        where: { id },
        data: {
          title: title ?? existing.title,
          lastVideoTime: lastVideoTime ?? existing.lastVideoTime,
          lastPdfPage: lastPdfPage ?? existing.lastPdfPage,
          summaryMarkdown: noteHtml ?? existing.summaryMarkdown,
        },
      });
      return { session: updated };
    }
  }

  const prev = memorySessions.get(id);
  const next: MemorySession = {
    id,
    title: title ?? prev?.title ?? "Çalışma Oturumu",
    noteHtml: noteHtml ?? prev?.noteHtml ?? "",
    lastVideoTime: lastVideoTime ?? prev?.lastVideoTime ?? 0,
    lastPdfPage: lastPdfPage ?? prev?.lastPdfPage ?? 1,
    updatedAt: new Date().toISOString(),
  };
  memorySessions.set(id, next);
  return { session: next };
});

app.get("/api/exports", async () => {
  if (prisma) {
    const rows = await prisma.exportedPdf.findMany({
      orderBy: { createdAt: "desc" },
    });
    return { exports: rows };
  }
  return { exports: memoryExports };
});

app.post<{
  Body: {
    sessionId?: string;
    template?: string;
    shareSlug?: string;
    html?: string;
  };
}>("/api/exports", async (request, reply) => {
  const { sessionId, template, shareSlug, html } = request.body ?? {};
  if (!sessionId || !html) {
    return reply.code(400).send({ error: "sessionId and html are required" });
  }

  const filename = `export-${crypto.randomUUID()}.html`;
  await fs.writeFile(path.join(UPLOAD_DIR, filename), html, "utf-8");
  const fileUrl = `/uploads/${filename}`;
  const slug = shareSlug || crypto.randomUUID().slice(0, 8);

  if (prisma) {
    const existingSession = await prisma.studySession.findUnique({
      where: { id: sessionId },
    });
    if (existingSession) {
      const validTemplate =
        template === "CORNELL_NOTES" || template === "VISUAL_CARDS"
          ? template
          : "ACADEMIC_MINIMAL";
      const created = await prisma.exportedPdf.create({
        data: {
          sessionId,
          template: validTemplate,
          fileUrl,
          shareSlug: slug,
        },
      });
      return { export: created };
    }
  }

  const record: MemoryExport = {
    id: `exp-${Date.now()}`,
    sessionId,
    template: template || "ACADEMIC_MINIMAL",
    shareSlug: slug,
    fileUrl,
    createdAt: new Date().toISOString(),
  };
  memoryExports.unshift(record);
  return { export: record };
});

interface TranscriptSegment {
  startSec: number;
  text: string;
}

interface AiSynthesisResult {
  summary: string;
  missingTerms: Array<{ term: string; explanation: string; timestampSec?: number }>;
  qaItems: Array<{ question: string; answer: string }>;
  provider: "gemini" | "local-synthesizer";
}

function stripHtmlTags(html: string): string {
  return html
    .replace(/<[^>]+>/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

function buildLocalSynthesis(
  sessionTitle: string,
  plainNotes: string,
  transcript: TranscriptSegment[]
): AiSynthesisResult {
  const transcriptText = transcript.map((t) => t.text).join(" ");
  const combined = `${plainNotes} ${transcriptText}`.trim();

  const summary = plainNotes
    ? `${sessionTitle} oturumunda alınan notlar ve medya içeriği sentezlendi. Temel odak: ${plainNotes.slice(0, 180)}${plainNotes.length > 180 ? "..." : ""}`
    : `${sessionTitle} için video transkripti ve çalışma materyalleri temel alınarak özet oluşturuldu.`;

  const missingTerms: AiSynthesisResult["missingTerms"] = [];
  if (transcript.length > 0) {
    for (const seg of transcript.slice(0, 3)) {
      const words = seg.text
        .split(/\s+/)
        .filter((w) => w.length > 5 && !plainNotes.toLowerCase().includes(w.toLowerCase()));
      if (words.length > 0) {
        missingTerms.push({
          term: words[0].replace(/[.,;:!?]/g, ""),
          explanation: seg.text,
          timestampSec: seg.startSec,
        });
      }
    }
  }

  if (missingTerms.length === 0) {
    missingTerms.push({
      term: "Kavram Pekiştirme",
      explanation:
        "Notlarınızdaki anahtar tanımları somut bir örnek ve zaman/karmaşıklık analizi ile destekleyin.",
    });
  }

  const qaItems: AiSynthesisResult["qaItems"] = [
    {
      question: `${sessionTitle} konusunun temel amacı ve çalışma prensibi nedir?`,
      answer: combined
        ? combined.slice(0, 160) + (combined.length > 160 ? "..." : "")
        : "Temel kavramlar, zaman/uzay karmaşıklığı ve pratik kullanım senaryoları üzerinden açıklanır.",
    },
    {
      question: "Bu konuda en sık karşılaşılan kenar durum (edge case) veya hata nedir?",
      answer:
        "Başlangıç/sınır koşullarının (ör. dengesiz yapı veya aşırı öğrenme oranı) doğrulanmaması performans ve doğruluk kaybına yol açar.",
    },
  ];

  return {
    summary,
    missingTerms,
    qaItems,
    provider: "local-synthesizer",
  };
}

app.post<{
  Body: {
    sessionTitle?: string;
    noteHtml?: string;
    transcript?: TranscriptSegment[];
  };
}>("/api/ai/synthesize", async (request) => {
  const {
    sessionTitle = "Çalışma Oturumu",
    noteHtml = "",
    transcript = [],
  } = request.body ?? {};
  const plainNotes = stripHtmlTags(noteHtml);

  const geminiKey = process.env.GEMINI_API_KEY;
  if (geminiKey) {
    try {
      const prompt = `Sen SyncNote Studio AI Ders Asistanısın. Türkçe yanıt ver ve SADECE geçerli JSON döndür.
Şema: {"summary": string, "missingTerms": [{"term": string, "explanation": string, "timestampSec": number}], "qaItems": [{"question": string, "answer": string}]}
Oturum: ${sessionTitle}
Ham Notlar: ${plainNotes || "(boş)"}
Transkript: ${JSON.stringify(transcript.slice(0, 12))}`;

      const res = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=${encodeURIComponent(
          geminiKey
        )}`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            contents: [{ parts: [{ text: prompt }] }],
            generationConfig: { responseMimeType: "application/json" },
          }),
        }
      );

      if (res.ok) {
        const json = (await res.json()) as {
          candidates?: Array<{
            content?: { parts?: Array<{ text?: string }> };
          }>;
        };
        const raw = json.candidates?.[0]?.content?.parts?.[0]?.text;
        if (raw) {
          const parsed = JSON.parse(raw) as Partial<AiSynthesisResult>;
          if (parsed.summary && Array.isArray(parsed.qaItems)) {
            return {
              summary: parsed.summary,
              missingTerms: parsed.missingTerms ?? [],
              qaItems: parsed.qaItems,
              provider: "gemini",
            };
          }
        }
      }
    } catch {
      // Fallback to local deterministic synthesizer
    }
  }

  return buildLocalSynthesis(sessionTitle, plainNotes, transcript);
});

app.post<{
  Body: {
    imageBase64?: string;
    strokeCount?: number;
    lineCount?: number;
    sessionTitle?: string;
  };
}>("/api/ai/handwriting", async (request, reply) => {
  const {
    imageBase64,
    strokeCount = 0,
    lineCount = 1,
    sessionTitle = "Ders Notu",
  } = request.body ?? {};

  if (!imageBase64 && strokeCount === 0) {
    return reply.code(400).send({ error: "No handwriting data provided" });
  }

  const geminiKey = process.env.GEMINI_API_KEY;
  if (geminiKey && imageBase64) {
    try {
      const cleanBase64 = imageBase64.replace(/^data:image\/\w+;base64,/, "");
      const res = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=${encodeURIComponent(
          geminiKey
        )}`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            contents: [
              {
                parts: [
                  {
                    text: "Bu görseldeki el yazısını kelimesi kelimesine oku. Kesinlikle tahmin yürütme veya yeni cümle uydurma; yalnızca görselde gerçekten yazan harf ve kelimeleri Türkçe yazımına göre düzeltip döndür. Okunamayan bir şey varsa boş string döndür.",
                  },
                  {
                    inlineData: {
                      mimeType: "image/png",
                      data: cleanBase64,
                    },
                  },
                ],
              },
            ],
            generationConfig: {
              temperature: 0.1,
            },
          }),
        }
      );

      if (res.ok) {
        const json = (await res.json()) as {
          candidates?: Array<{
            content?: { parts?: Array<{ text?: string }> };
          }>;
        };
        const text = json.candidates?.[0]?.content?.parts?.[0]?.text?.trim();
        if (text) {
          return { text, provider: "gemini-vision", needsReview: false };
        }
      }
    } catch {
      // Fall through to honest review response
    }
  }

  return {
    text: "",
    provider: "manual-review",
    needsReview: true,
    reason: geminiKey
      ? "El yazısı net okunamadı, lütfen kontrol edin."
      : "Sunucuda GEMINI_API_KEY tanımlı değil; el yazınızı aşağıda onaylayıp ekleyebilirsiniz.",
  };
});

/**
 * Google / Apple (iOS) OAuth sign-in endpoint.
 * Upserts user in PostgreSQL (via Prisma) or in-memory fallback and returns user + session token.
 */
app.post<{
  Body: {
    provider?: "google" | "apple";
    email?: string;
    name?: string;
  };
}>("/api/auth/oauth", async (request, reply) => {
  const { provider = "google", email, name } = request.body ?? {};
  if (!email || !email.includes("@")) {
    return reply.code(400).send({ error: "Geçerli bir e-posta adresi gerekli." });
  }

  const normalizedEmail = email.trim().toLowerCase();
  const displayName = (name ?? "").trim() || normalizedEmail.split("@")[0];
  const userId = `usr-${crypto
    .createHash("sha256")
    .update(normalizedEmail)
    .digest("hex")
    .slice(0, 16)}`;

  if (prisma) {
    const user = await prisma.user.upsert({
      where: { email: normalizedEmail },
      update: { name: displayName },
      create: {
        id: userId,
        email: normalizedEmail,
        name: displayName,
      },
    });
    return {
      user: { ...user, provider },
      token: `sn-tok-${user.id}`,
    };
  }

  const memUser: MemoryUser = {
    id: userId,
    email: normalizedEmail,
    name: displayName,
    provider,
    updatedAt: new Date().toISOString(),
  };
  memoryUsers.set(userId, memUser);
  return {
    user: memUser,
    token: `sn-tok-${userId}`,
  };
});

/**
 * Cloud backup & restore so deleting/reinstalling the app never loses user notebooks.
 */
app.post<{
  Params: { userId: string };
  Body: Record<string, unknown>;
}>("/api/backup/:userId", async (request) => {
  const { userId } = request.params;
  const payload = request.body ?? {};
  const backupFile = path.join(UPLOAD_DIR, `backup-${path.basename(userId)}.json`);
  const record = {
    userId,
    backedUpAt: new Date().toISOString(),
    ...payload,
  };
  memoryBackups.set(userId, record);
  await fs.writeFile(backupFile, JSON.stringify(record), "utf-8");
  return { ok: true, backedUpAt: record.backedUpAt };
});

app.get<{ Params: { userId: string } }>(
  "/api/backup/:userId",
  async (request, reply) => {
    const { userId } = request.params;
    const mem = memoryBackups.get(userId);
    if (mem) return mem;

    const backupFile = path.join(UPLOAD_DIR, `backup-${path.basename(userId)}.json`);
    try {
      const raw = await fs.readFile(backupFile, "utf-8");
      const parsed = JSON.parse(raw) as Record<string, unknown>;
      memoryBackups.set(userId, parsed);
      return parsed;
    } catch {
      return reply.code(404).send({ error: "No cloud backup found for user" });
    }
  }
);

const port = Number(process.env.PORT ?? 4000);

try {
  await app.listen({ port, host: "0.0.0.0" });
} catch (err) {
  app.log.error(err);
  process.exit(1);
}
