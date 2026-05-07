import admin from "firebase-admin";
import type { FastifyReply, FastifyRequest } from "fastify";
import { prisma } from "./db.js";

export type AuthUser = {
  uid: string;
  email: string | null;
  name: string | null;
  picture: string | null;
};

export type RequestWithAuth = FastifyRequest & {
  authUser: AuthUser;
  profile: Awaited<ReturnType<typeof ensureProfileForAuthUser>>;
};

let firebaseApp: admin.app.App | null = null;

function getFirebaseApp() {
  if (firebaseApp) return firebaseApp;
  if (admin.apps.length > 0 && admin.apps[0]) {
    firebaseApp = admin.apps[0];
    return firebaseApp;
  }

  const projectId = process.env.FIREBASE_PROJECT_ID;
  const clientEmail = process.env.FIREBASE_CLIENT_EMAIL;
  const privateKey = process.env.FIREBASE_PRIVATE_KEY?.replace(/\\n/g, "\n");

  if (projectId && clientEmail && privateKey) {
    firebaseApp = admin.initializeApp({
      credential: admin.credential.cert({ projectId, clientEmail, privateKey }),
      storageBucket: process.env.FIREBASE_STORAGE_BUCKET,
    });
  } else {
    firebaseApp = admin.initializeApp({
      credential: admin.credential.applicationDefault(),
      projectId,
      storageBucket: process.env.FIREBASE_STORAGE_BUCKET,
    });
  }

  return firebaseApp;
}

function slugify(value: string) {
  return value
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "")
    .slice(0, 48);
}

function handleFromEmail(email: string | null, uid: string) {
  const localPart = email?.split("@")[0] ?? `user-${uid.slice(0, 8)}`;
  return slugify(localPart) || `user-${uid.slice(0, 8)}`;
}

async function uniqueHandle(base: string, authProviderId: string) {
  let handle = base;
  let suffix = 1;
  for (;;) {
    const existing = await prisma.profile.findUnique({ where: { handle } });
    if (!existing || existing.authProviderId === authProviderId) return handle;
    suffix += 1;
    handle = `${base}-${suffix}`;
  }
}

export async function ensureProfileForAuthUser(user: AuthUser) {
  const existing = await prisma.profile.findUnique({
    where: { authProviderId: user.uid },
  });
  if (existing) return existing;

  const handle = await uniqueHandle(handleFromEmail(user.email, user.uid), user.uid);
  return prisma.profile.create({
    data: {
      id: `firebase-${user.uid}`,
      authProviderId: user.uid,
      email: user.email,
      displayName: user.name ?? handle,
      handle,
      avatarUrl: user.picture,
      joinedLabel: new Date().toLocaleString("en-US", {
        month: "short",
        year: "numeric",
        timeZone: "UTC",
      }),
    },
  });
}

export async function getAuthUser(request: FastifyRequest): Promise<AuthUser | null> {
  const devUid = request.headers["x-dev-auth-uid"];
  if (process.env.ALLOW_DEV_AUTH === "true" && typeof devUid === "string") {
    return {
      uid: `dev:${devUid}`,
      email: request.headers["x-dev-auth-email"]?.toString() ?? `${devUid}@example.com`,
      name: request.headers["x-dev-auth-name"]?.toString() ?? devUid,
      picture: null,
    };
  }

  const authHeader = request.headers.authorization;
  const token = authHeader?.startsWith("Bearer ") ? authHeader.slice(7) : null;
  if (!token) return null;

  const decoded = await getFirebaseApp().auth().verifyIdToken(token);
  return {
    uid: decoded.uid,
    email: decoded.email ?? null,
    name: decoded.name ?? null,
    picture: decoded.picture ?? null,
  };
}

export async function requireAuth(request: FastifyRequest, reply: FastifyReply) {
  const authUser = await getAuthUser(request);
  if (!authUser) {
    const error = new Error("Authentication required");
    (error as Error & { statusCode?: number }).statusCode = 401;
    throw error;
  }
  const profile = await ensureProfileForAuthUser(authUser);
  const authedRequest = request as RequestWithAuth;
  authedRequest.authUser = authUser;
  authedRequest.profile = profile;
}
