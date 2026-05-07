import type { Post, PostImage, Profile } from "@prisma/client";

type PostWithRelations = Post & {
  images: PostImage[];
  owner: Profile;
};

export function serializeProfile(profile: Profile) {
  return {
    id: profile.id,
    displayName: profile.displayName,
    handle: profile.handle,
    avatarUrl: profile.avatarUrl,
    joinedLabel: profile.joinedLabel,
  };
}

export function serializePost(post: PostWithRelations) {
  return {
    id: post.id,
    title: post.title,
    type: post.type,
    description: post.description,
    address: post.address,
    location: post.location,
    lat: post.lat,
    lng: post.lng,
    displayTime: post.displayTime,
    host: post.host,
    price: post.price,
    rateAmount: post.rateAmount,
    rateDetail: post.rateDetail,
    phone: post.phone,
    email: post.email,
    chat: post.chat,
    status: post.status,
    expiresAt: post.expiresAt?.toISOString() ?? null,
    createdAt: post.createdAt.toISOString(),
    images: post.images
      .sort((a, b) => a.sortOrder - b.sortOrder)
      .map((image) => image.url),
    profile: serializeProfile(post.owner),
  };
}
