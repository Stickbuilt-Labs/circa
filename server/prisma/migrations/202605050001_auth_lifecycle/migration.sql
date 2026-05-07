ALTER TABLE "profiles" ADD COLUMN "authProviderId" TEXT;
ALTER TABLE "profiles" ADD COLUMN "email" TEXT;

ALTER TABLE "posts" ADD COLUMN "archivedAt" TIMESTAMP(3);

ALTER TABLE "post_images" ADD COLUMN "storagePath" TEXT;

CREATE UNIQUE INDEX "profiles_authProviderId_key" ON "profiles"("authProviderId");
CREATE INDEX "posts_createdAt_idx" ON "posts"("createdAt");
CREATE INDEX "posts_expiresAt_idx" ON "posts"("expiresAt");

UPDATE "profiles"
SET "authProviderId" = 'demo:avery-lin',
    "email" = 'avery@example.com'
WHERE "id" = 'avery-lin';
