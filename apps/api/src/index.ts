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

const port = Number(process.env.PORT ?? 4000);

try {
  await app.listen({ port, host: "0.0.0.0" });
} catch (err) {
  app.log.error(err);
  process.exit(1);
}
