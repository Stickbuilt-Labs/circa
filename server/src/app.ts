import cors from "@fastify/cors";
import Fastify, { type FastifyInstance } from "fastify";
import { prisma } from "./db.js";
import { requireAuth, type RequestWithAuth } from "./auth.js";
import { serializePost, serializeProfile } from "./serializers.js";

const postInclude = {
  owner: true,
  images: { orderBy: { sortOrder: "asc" as const } },
};

type Body = Record<string, unknown>;

function slugify(value: string) {
  return value
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "")
    .slice(0, 64);
}

function uniqueId(prefix: string, title: string) {
  return `${prefix}-${slugify(title)}-${Date.now().toString(36)}`;
}

function httpError(statusCode: number, message: string) {
  const error = new Error(message);
  (error as Error & { statusCode?: number }).statusCode = statusCode;
  return error;
}

function requireString(body: Body, key: string, maxLength = 240) {
  const value = body[key];
  if (typeof value !== "string" || value.trim().length === 0) {
    throw httpError(400, `${key} is required`);
  }
  const trimmed = value.trim();
  if (trimmed.length > maxLength) {
    throw httpError(400, `${key} must be ${maxLength} characters or fewer`);
  }
  return trimmed;
}

function optionalString(body: Body, key: string, maxLength = 5000) {
  const value = body[key];
  if (value == null) return null;
  if (typeof value !== "string") throw httpError(400, `${key} must be a string`);
  const trimmed = value.trim();
  if (!trimmed) return null;
  if (trimmed.length > maxLength) {
    throw httpError(400, `${key} must be ${maxLength} characters or fewer`);
  }
  return trimmed;
}

function optionalNumber(body: Body, key: string) {
  const value = body[key];
  if (value == null) return null;
  if (typeof value !== "number" || !Number.isFinite(value)) {
    throw httpError(400, `${key} must be a number`);
  }
  return value;
}

function allowedStatus(value: string | undefined) {
  if (!value) return "active";
  if (["active", "expired", "archived", "past", "all"].includes(value)) return value;
  throw httpError(400, "Invalid status");
}

function pagination(query: Record<string, string | undefined>) {
  const limit = Math.min(Math.max(Number(query.limit) || 50, 1), 100);
  const offset = Math.max(Number(query.offset) || 0, 0);
  return { limit, offset };
}

function distanceMiles(lat: number, lng: number, postLat: number, postLng: number) {
  const raw =
    Math.sin((lat * Math.PI) / 180) * Math.sin((postLat * Math.PI) / 180) +
    Math.cos((lat * Math.PI) / 180) *
      Math.cos((postLat * Math.PI) / 180) *
      Math.cos(((postLng - lng) * Math.PI) / 180);
  return 3958.8 * Math.acos(Math.min(1, Math.max(-1, raw)));
}

async function assertOwner(postId: string, ownerId: string) {
  const post = await prisma.post.findUnique({ where: { id: postId } });
  if (!post) throw httpError(404, "Post not found");
  if (post.ownerId !== ownerId) throw httpError(403, "You do not own this post");
  return post;
}

function buildPostUpdate(body: Body) {
  const data: Record<string, unknown> = {};
  for (const key of [
    "title",
    "type",
    "description",
    "address",
    "location",
    "displayTime",
    "host",
    "price",
    "rateAmount",
    "rateDetail",
    "phone",
    "email",
    "chat",
  ]) {
    if (key in body) data[key] = optionalString(body, key);
  }
  if ("title" in body) data.title = requireString(body, "title");
  if ("type" in body) data.type = requireString(body, "type", 80);
  if ("description" in body) data.description = requireString(body, "description", 5000);
  if ("lat" in body) data.lat = optionalNumber(body, "lat");
  if ("lng" in body) data.lng = optionalNumber(body, "lng");
  if ("status" in body) {
    const status = optionalString(body, "status", 20);
    if (status && !["active", "expired", "archived"].includes(status)) {
      throw httpError(400, "Invalid status");
    }
    data.status = status;
    data.archivedAt = status === "archived" ? new Date() : null;
  }
  return data;
}

export async function buildApp(): Promise<FastifyInstance> {
  const app = Fastify({ logger: process.env.NODE_ENV !== "test" });
  const allowedOrigins = (process.env.ALLOWED_ORIGINS ?? "")
    .split(",")
    .map((origin) => origin.trim())
    .filter(Boolean);

  await app.register(cors, {
    origin: (origin, cb) => {
      if (!origin || allowedOrigins.length === 0 || allowedOrigins.includes(origin)) {
        cb(null, true);
        return;
      }
      cb(new Error("Origin not allowed"), false);
    },
  });

  app.setErrorHandler((error, _request, reply) => {
    const typedError = error as Error & { statusCode?: number };
    const statusCode = typedError.statusCode ?? 500;
    reply.code(statusCode).send({
      error: statusCode >= 500 ? "Internal server error" : typedError.message,
    });
  });

  app.get("/health", async () => {
    await prisma.$queryRaw`SELECT 1`;
    return { ok: true };
  });

  app.get("/me", { preHandler: requireAuth }, async (request) => {
    const profile = (request as RequestWithAuth).profile;
    return { item: serializeProfile(profile) };
  });

  app.get("/posts", async (request) => {
    const query = request.query as Record<string, string | undefined>;
    const status = allowedStatus(query.status);
    const { limit, offset } = pagination(query);
    const where: Record<string, unknown> = {};

    if (status !== "all" && status !== "past") where.status = status;
    if (status === "past") where.status = { in: ["expired", "archived", "past"] };
    if (query.type) where.type = query.type;
    if (query.ownerId) where.ownerId = query.ownerId;
    if (query.q) {
      where.OR = [
        { title: { contains: query.q, mode: "insensitive" } },
        { type: { contains: query.q, mode: "insensitive" } },
        { description: { contains: query.q, mode: "insensitive" } },
        { location: { contains: query.q, mode: "insensitive" } },
      ];
    }
    if (query.likedBy) where.likes = { some: { profileId: query.likedBy } };

    const [total, posts] = await Promise.all([
      prisma.post.count({ where }),
      prisma.post.findMany({
        where,
        include: postInclude,
        orderBy: { createdAt: "desc" },
        take: limit,
        skip: offset,
      }),
    ]);

    const lat = Number(query.lat);
    const lng = Number(query.lng);
    const radiusMiles = Number(query.radiusMiles);
    const filtered =
      Number.isFinite(lat) && Number.isFinite(lng) && Number.isFinite(radiusMiles)
        ? posts.filter((post) => {
            if (post.lat == null || post.lng == null) return true;
            return distanceMiles(lat, lng, post.lat, post.lng) <= radiusMiles;
          })
        : posts;

    return { items: filtered.map(serializePost), page: { limit, offset, total } };
  });

  app.get("/posts/:id", async (request, reply) => {
    const { id } = request.params as { id: string };
    const post = await prisma.post.findUnique({ where: { id }, include: postInclude });
    if (!post) {
      reply.code(404);
      return { error: "Post not found" };
    }
    return { item: serializePost(post) };
  });

  app.post("/posts", { preHandler: requireAuth }, async (request, reply) => {
    const body = request.body as Body;
    const profile = (request as RequestWithAuth).profile;
    const title = requireString(body, "title");
    const type = requireString(body, "type", 80);
    const description = requireString(body, "description", 5000);
    const expiresInDays =
      typeof body.expiresInDays === "number" && body.expiresInDays > 0
        ? Math.min(Math.round(body.expiresInDays), 30)
        : 7;
    const images = Array.isArray(body.images)
      ? body.images.filter((url): url is string => typeof url === "string" && url.trim().length > 0)
      : [];
    const id = uniqueId("post", title);

    const post = await prisma.post.create({
      data: {
        id,
        ownerId: profile.id,
        title,
        type,
        description,
        address: optionalString(body, "address") ?? "Address shared in post",
        location: optionalString(body, "location"),
        lat: optionalNumber(body, "lat"),
        lng: optionalNumber(body, "lng"),
        displayTime: optionalString(body, "displayTime") ?? "Active now",
        host: optionalString(body, "host") ?? profile.displayName,
        price: optionalString(body, "price"),
        rateAmount: optionalString(body, "rateAmount"),
        rateDetail: optionalString(body, "rateDetail"),
        phone: optionalString(body, "phone"),
        email: optionalString(body, "email"),
        chat: optionalString(body, "chat"),
        status: "active",
        expiresAt: new Date(Date.now() + expiresInDays * 24 * 60 * 60 * 1000),
        images: {
          create: images.map((url, index) => ({
            id: `${id}-image-${index}`,
            url,
            sortOrder: index,
          })),
        },
      },
      include: postInclude,
    });

    reply.code(201);
    return { item: serializePost(post) };
  });

  app.patch("/posts/:id", { preHandler: requireAuth }, async (request) => {
    const { id } = request.params as { id: string };
    const profile = (request as RequestWithAuth).profile;
    await assertOwner(id, profile.id);
    const post = await prisma.post.update({
      where: { id },
      data: buildPostUpdate(request.body as Body),
      include: postInclude,
    });
    return { item: serializePost(post) };
  });

  app.delete("/posts/:id", { preHandler: requireAuth }, async (request) => {
    const { id } = request.params as { id: string };
    const profile = (request as RequestWithAuth).profile;
    await assertOwner(id, profile.id);
    await prisma.post.update({
      where: { id },
      data: { status: "archived", archivedAt: new Date() },
    });
    return { ok: true };
  });

  app.post("/posts/:id/images", { preHandler: requireAuth }, async (request, reply) => {
    const { id: postId } = request.params as { id: string };
    const profile = (request as RequestWithAuth).profile;
    await assertOwner(postId, profile.id);
    const body = request.body as Body;
    const url = requireString(body, "url", 2000);
    const storagePath = optionalString(body, "storagePath", 1000);
    const count = await prisma.postImage.count({ where: { postId } });
    const image = await prisma.postImage.create({
      data: {
        id: `${postId}-image-${Date.now().toString(36)}`,
        postId,
        url,
        storagePath,
        sortOrder: count,
      },
    });
    reply.code(201);
    return { item: image };
  });

  app.post("/posts/:id/like", { preHandler: requireAuth }, async (request) => {
    const { id: postId } = request.params as { id: string };
    const profile = (request as RequestWithAuth).profile;
    const body = (request.body ?? {}) as Body;
    const statusLabel = optionalString(body, "statusLabel", 120) ?? "Liked";
    const like = await prisma.like.upsert({
      where: { profileId_postId: { profileId: profile.id, postId } },
      create: {
        id: `like-${profile.id}-${postId}`,
        profileId: profile.id,
        postId,
        statusLabel,
        isActive: true,
      },
      update: { statusLabel, isActive: true },
    });
    return { item: like };
  });

  app.delete("/posts/:id/like", { preHandler: requireAuth }, async (request) => {
    const { id: postId } = request.params as { id: string };
    const profile = (request as RequestWithAuth).profile;
    await prisma.like.deleteMany({ where: { profileId: profile.id, postId } });
    return { ok: true };
  });

  app.get("/profiles/:id", async (request, reply) => {
    const { id } = request.params as { id: string };
    const profile = await prisma.profile.findUnique({ where: { id } });
    if (!profile) {
      reply.code(404);
      return { error: "Profile not found" };
    }
    const [postCount, likeCount] = await Promise.all([
      prisma.post.count({ where: { ownerId: id, status: "active" } }),
      prisma.like.count({ where: { profileId: id, isActive: true } }),
    ]);
    return { item: { ...serializeProfile(profile), postCount, likeCount } };
  });

  app.get("/profiles/:id/posts", async (request) => {
    const { id } = request.params as { id: string };
    const query = request.query as Record<string, string | undefined>;
    const status = allowedStatus(query.status);
    const where: Record<string, unknown> = { ownerId: id };
    if (status === "past") where.status = { in: ["expired", "archived", "past"] };
    else if (status !== "all") where.status = status;
    const posts = await prisma.post.findMany({
      where,
      include: postInclude,
      orderBy: { createdAt: "desc" },
    });
    return { items: posts.map(serializePost) };
  });

  app.get("/profiles/:id/likes", async (request) => {
    const { id } = request.params as { id: string };
    const query = request.query as Record<string, string | undefined>;
    const isActive = query.status === "expired" ? false : true;
    const likes = await prisma.like.findMany({
      where: { profileId: id, isActive },
      include: { post: { include: postInclude } },
      orderBy: { createdAt: "desc" },
    });
    return {
      items: likes.map((like) => ({
        status: like.statusLabel,
        post: serializePost(like.post),
      })),
    };
  });

  app.addHook("onClose", async () => {
    await prisma.$disconnect();
  });

  return app;
}
