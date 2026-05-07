import assert from "node:assert/strict";
import test from "node:test";
import { buildApp } from "../src/app.js";

test("public reads and authenticated writes enforce ownership", async (t) => {
  if (!process.env.DATABASE_URL) {
    t.skip("DATABASE_URL is required for API integration tests");
    return;
  }
  process.env.NODE_ENV = "test";
  process.env.ALLOW_DEV_AUTH = "true";

  const app = await buildApp();
  t.after(async () => {
    await app.close();
  });

  const publicPosts = await app.inject({ method: "GET", url: "/posts?limit=3" });
  assert.equal(publicPosts.statusCode, 200);
  assert.ok(Array.isArray(publicPosts.json().items));

  const unauthenticatedCreate = await app.inject({
    method: "POST",
    url: "/posts",
    payload: {
      title: "Unauthorized Test Post",
      type: "General",
      description: "Should not create.",
    },
  });
  assert.equal(unauthenticatedCreate.statusCode, 401);

  const create = await app.inject({
    method: "POST",
    url: "/posts",
    headers: {
      "x-dev-auth-uid": "owner",
      "x-dev-auth-email": "owner@example.com",
      "x-dev-auth-name": "Owner",
    },
    payload: {
      title: `API Test Post ${Date.now()}`,
      type: "General",
      description: "Created by the API integration test.",
      expiresInDays: 7,
    },
  });
  assert.equal(create.statusCode, 201);
  const postId = create.json().item.id as string;

  const nonOwnerPatch = await app.inject({
    method: "PATCH",
    url: `/posts/${postId}`,
    headers: {
      "x-dev-auth-uid": "not-owner",
      "x-dev-auth-email": "not-owner@example.com",
      "x-dev-auth-name": "Not Owner",
    },
    payload: { title: "Should Fail" },
  });
  assert.equal(nonOwnerPatch.statusCode, 403);

  const ownerPatch = await app.inject({
    method: "PATCH",
    url: `/posts/${postId}`,
    headers: {
      "x-dev-auth-uid": "owner",
      "x-dev-auth-email": "owner@example.com",
      "x-dev-auth-name": "Owner",
    },
    payload: { title: "Updated API Test Post" },
  });
  assert.equal(ownerPatch.statusCode, 200);
  assert.equal(ownerPatch.json().item.title, "Updated API Test Post");

  const like = await app.inject({
    method: "POST",
    url: `/posts/${postId}/like`,
    headers: {
      "x-dev-auth-uid": "not-owner",
      "x-dev-auth-email": "not-owner@example.com",
      "x-dev-auth-name": "Not Owner",
    },
    payload: { statusLabel: "Liked by test" },
  });
  assert.equal(like.statusCode, 200);

  const unlike = await app.inject({
    method: "DELETE",
    url: `/posts/${postId}/like`,
    headers: {
      "x-dev-auth-uid": "not-owner",
      "x-dev-auth-email": "not-owner@example.com",
      "x-dev-auth-name": "Not Owner",
    },
  });
  assert.equal(unlike.statusCode, 200);

  const archive = await app.inject({
    method: "DELETE",
    url: `/posts/${postId}`,
    headers: {
      "x-dev-auth-uid": "owner",
      "x-dev-auth-email": "owner@example.com",
      "x-dev-auth-name": "Owner",
    },
  });
  assert.equal(archive.statusCode, 200);
});
