import "dotenv/config";
import { PrismaClient } from "@prisma/client";

const prisma = new PrismaClient();

const profileId = "avery-lin";
const communityProfileId = "circa-community";

const images = {
  profile:
    "https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?auto=format&fit=crop&w=600&q=80",
  openMic:
    "https://images.unsplash.com/photo-1511379938547-c1f69419868d?auto=format&fit=crop&w=1200&q=80",
  barista:
    "https://images.unsplash.com/photo-1509042239860-f550ce710b93?auto=format&fit=crop&w=1200&q=80",
  cat:
    "https://images.unsplash.com/photo-1518791841217-8f162f1e1131?auto=format&fit=crop&w=1200&q=80",
  boxes:
    "https://images.unsplash.com/photo-1505691938895-1758d7feb511?auto=format&fit=crop&w=1200&q=80",
  bike:
    "https://images.unsplash.com/photo-1485965120184-e220f721d03e?auto=format&fit=crop&w=1200&q=80",
  cleanup:
    "https://images.unsplash.com/photo-1469571486292-0ba58a3f068b?auto=format&fit=crop&w=1200&q=80",
  potluck:
    "https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=1200&q=80",
  dog:
    "https://images.unsplash.com/photo-1518717758536-85ae29035b6d?auto=format&fit=crop&w=1200&q=80",
  market:
    "https://images.unsplash.com/photo-1506806732259-39c2d0268443?auto=format&fit=crop&w=1200&q=80",
  yoga:
    "https://images.unsplash.com/photo-1545205597-3d9d02c29597?auto=format&fit=crop&w=1200&q=80",
  art:
    "https://images.unsplash.com/photo-1500530855697-b586d89ba3ee?auto=format&fit=crop&w=1200&q=80",
  coffeeShop:
    "https://images.unsplash.com/photo-1445116572660-236099ec97a0?auto=format&fit=crop&w=1200&q=80",
  studio:
    "https://images.unsplash.com/photo-1520607162513-77705c0f0d4a?auto=format&fit=crop&w=1200&q=80",
  guitar:
    "https://images.unsplash.com/photo-1510915361894-db8b60106cb1?auto=format&fit=crop&w=1200&q=80",
};

type SeedPost = {
  id: string;
  ownerId: string;
  title: string;
  type: string;
  description: string;
  address?: string;
  location?: string;
  lat?: number;
  lng?: number;
  displayTime: string;
  host: string;
  status?: string;
  price?: string;
  rateAmount?: string;
  rateDetail?: string;
  imageUrls: string[];
};

const publicPosts: SeedPost[] = [
  {
    id: "explore-open-mic-night",
    ownerId: communityProfileId,
    title: "Open Mic Night",
    type: "Event",
    description: "Live sets, open signup, and local performers all night.",
    address: "Location shared in post",
    location: "Barley & Grain",
    displayTime: "Active now",
    host: "Circa Community",
    imageUrls: [images.openMic],
  },
  {
    id: "explore-morning-barista",
    ownerId: communityProfileId,
    title: "Morning Barista",
    type: "Gig",
    description: "Cafe hiring for early shift, weekends optional.",
    address: "Location shared in post",
    location: "Hearthside Cafe",
    displayTime: "Active now",
    host: "Circa Community",
    rateAmount: "$24",
    rateDetail: "per hour",
    imageUrls: [images.barista],
  },
  {
    id: "explore-lost-cat-near-4th-ave",
    ownerId: communityProfileId,
    title: "Lost Cat Near 4th Ave",
    type: "Alert",
    description: "Grey tabby, green eyes, last seen by the park.",
    address: "Location shared in post",
    location: "Gold Medal Park",
    displayTime: "Active now",
    host: "Circa Community",
    imageUrls: [images.cat],
  },
  {
    id: "explore-need-moving-boxes",
    ownerId: communityProfileId,
    title: "Need Moving Boxes",
    type: "Request",
    description: "Looking for medium boxes, can pick up today.",
    address: "Location shared in post",
    location: "North Loop",
    displayTime: "Active now",
    host: "Circa Community",
    imageUrls: [images.boxes],
  },
  {
    id: "explore-vintage-bike-sale",
    ownerId: communityProfileId,
    title: "Vintage Bike Sale",
    type: "Sale",
    description: "Restored commuter bikes, test rides available.",
    address: "Location shared in post",
    location: "North Loop Vintage Garage",
    displayTime: "All week",
    host: "North Loop Vintage",
    imageUrls: [images.bike],
  },
  {
    id: "explore-community-cleanup",
    ownerId: communityProfileId,
    title: "Community Cleanup",
    type: "Event",
    description: "Join neighbors for a park cleanup Saturday.",
    address: "Location shared in post",
    location: "West River Park",
    displayTime: "Sat · 9:00 AM",
    host: "Circa Community",
    imageUrls: [images.cleanup],
  },
  {
    id: "map-north-loop-mixer",
    ownerId: communityProfileId,
    title: "North Loop Mixer",
    type: "Event",
    description: "Live DJ set, rooftop snacks, and local startup teams.",
    address: "88 Kearny St, San Francisco, CA",
    location: "Kearny Rooftop Lounge",
    lat: 37.7887,
    lng: -122.4041,
    displayTime: "Fri · 7:00 PM",
    host: "Alloy Lounge",
    imageUrls: [images.art, images.market],
  },
  {
    id: "map-neighborhood-potluck",
    ownerId: communityProfileId,
    title: "Neighborhood Potluck",
    type: "Event",
    description: "Bring a dish and meet your neighbors in the warehouse district.",
    address: "55 Tehama St, San Francisco, CA",
    location: "SoMa Warehouse Hall",
    lat: 37.7873,
    lng: -122.3967,
    displayTime: "Sat · 5:30 PM",
    host: "North Loop Collective",
    imageUrls: [images.potluck, images.cleanup],
  },
  {
    id: "map-open-mic-at-barley",
    ownerId: communityProfileId,
    title: "Open Mic at Barley",
    type: "Event",
    description: "Acoustic night with featured local artists.",
    address: "498 11th St, San Francisco, CA",
    location: "Barley & Grain Stage",
    lat: 37.7719,
    lng: -122.4126,
    displayTime: "Thu · 8:00 PM",
    host: "Barley & Grain",
    imageUrls: [images.openMic],
  },
  {
    id: "map-vintage-bike-sale",
    ownerId: communityProfileId,
    title: "Vintage Bike Sale",
    type: "Sale",
    description: "Rare vintage bikes for sale. DM for the listing.",
    address: "1029 Market St, San Francisco, CA",
    location: "North Loop Vintage Garage",
    lat: 37.7821,
    lng: -122.4102,
    displayTime: "All week",
    host: "North Loop Vintage",
    imageUrls: [images.bike, images.guitar],
  },
  {
    id: "map-coffee-pop-up",
    ownerId: communityProfileId,
    title: "Coffee Pop-up",
    type: "Event",
    description: "Single-origin pourovers and pastries in the atrium.",
    address: "1 Ferry Building, San Francisco, CA",
    location: "Ferry Building Atrium",
    lat: 37.7954,
    lng: -122.3937,
    displayTime: "Today · 10:00 AM",
    host: "Bright Brew",
    imageUrls: [images.coffeeShop, images.barista],
  },
  {
    id: "map-design-studio-open-house",
    ownerId: communityProfileId,
    title: "Design Studio Open House",
    type: "Event",
    description: "Tour the studio and meet the creative team.",
    address: "222 2nd St, San Francisco, CA",
    location: "Studio Echo HQ",
    lat: 37.7864,
    lng: -122.3997,
    displayTime: "Sun · 2:00 PM",
    host: "Studio Echo",
    imageUrls: [images.studio, images.art],
  },
];

const profileActivePosts: SeedPost[] = [
  ["Need Moving Boxes", "Request", "Oct 4", images.boxes, "North Loop"],
  ["Community Note", "General", "Oct 5", images.cleanup, "West River Park"],
  ["Sunset Yoga Class $12", "Event", "Feb 2 · 6:30 PM", images.yoga, "Riverfront Lawn"],
  ["Guitar Lessons $25/hr", "Gig", "Feb 3 · 5:00 PM", images.guitar, "Downtown Studio"],
  ["Pop-up Art Market $8 entry", "Event", "Feb 5 · 11:00 AM", images.market, "Mill City Hall"],
  ["Vintage Desk Lamp $30", "Sale", "Feb 6 · 1:00 PM", images.art, "Warehouse District"],
  ["Need Snow Shovel Help $15", "Request", "Feb 6 · 8:00 AM", images.boxes, "North Loop"],
  ["Lost Dog Alert $100 Reward", "Alert", "Feb 1 · 9:10 PM", images.dog, "Gold Medal Park"],
  ["Curbside Coffee Pop-up $4", "Business", "Feb 7 · 7:00 AM", images.coffeeShop, "Stone Arch Plaza"],
  ["Community Cleanup Brunch $5", "Announcement", "Feb 7 · 9:30 AM", images.cleanup, "West River Park"],
  ["Basement Storage Boxes $20", "Sale", "Feb 8 · 2:30 PM", images.boxes, "Cedar Riverside"],
  ["Open Mic Host Needed $60", "Gig", "Feb 9 · 8:00 PM", images.openMic, "Barley & Grain"],
].map(([title, type, displayTime, imageUrl, location]) => ({
  id: `profile-active-${slugify(title)}`,
  ownerId: profileId,
  title,
  type,
  displayTime,
  location,
  address: "Address shared in post",
  description: "Post details appear here. Open the full post for updates.",
  host: "Posted by you",
  status: "active",
  imageUrls: [imageUrl],
}));

const profilePastPosts: SeedPost[] = [
  ["Open Mic Night", "Event", "Sep 21", images.openMic, "Barley & Grain"],
  ["Lost Cat Near 4th Ave", "Alert", "Sep 18", images.cat, "Gold Medal Park"],
  ["Neighborhood Potluck $10 plate", "Event", "Jan 20 · 6:00 PM", images.potluck, "Riverfront Warehouse Hall"],
  ["Weekend Dog Walker $45", "Gig", "Jan 18 · 9:00 AM", images.dog, "North Loop"],
  ["Used Road Bike $220", "Sale", "Jan 16 · 3:00 PM", images.bike, "North Loop Vintage Garage"],
  ["Furniture Moving Help $35", "Request", "Jan 15 · 4:30 PM", images.boxes, "Mill City"],
  ["Community Note: Street Closure $0", "General", "Jan 14 · 7:15 AM", images.market, "Nicollet Mall"],
  ["Cat Found Near 5th Ave $50 reward", "Alert", "Jan 12 · 9:00 PM", images.cat, "Gold Medal Park"],
  ["Art Studio Tour $12", "Event", "Jan 10 · 2:00 PM", images.studio, "Northeast Arts Center"],
  ["Coffee Pop-up Shift $80", "Gig", "Jan 9 · 6:00 AM", images.barista, "Downtown"],
  ["Garage Sale Bundle $50", "Sale", "Jan 8 · 10:00 AM", images.boxes, "Boom Island Park"],
  ["Community Cleanup Crew $20 lunch", "Announcement", "Jan 7 · 8:00 AM", images.cleanup, "West River Park"],
].map(([title, type, displayTime, imageUrl, location]) => ({
  id: `profile-past-${slugify(title)}`,
  ownerId: profileId,
  title,
  type,
  displayTime,
  location,
  address: "Address shared in post",
  description: "Post details appear here. Open the full post for updates.",
  host: "Posted by you",
  status: "past",
  imageUrls: [imageUrl],
}));

const likedRows = [
  ["Need Moving Boxes", "Request", "Liked", images.boxes, "North Loop", true],
  ["Community Note", "General", "Liked", images.cleanup, "West River Park", true],
  ["Neighborhood Potluck", "Event", "Liked", images.potluck, "Riverfront Warehouse Hall", true],
  ["Weekend Dog Walker", "Gig", "Liked", images.dog, "North Loop", true],
  ["Need a Ladder", "Request", "Liked", images.boxes, "Mill City", true],
  ["Guitar Lessons $25/hr", "Gig", "Liked · Feb 2 · 5:30 PM", images.guitar, "Downtown Studio", true],
  ["Art Walk Tickets $15", "Event", "Liked · Feb 3 · 7:00 PM", images.art, "Mill City Arts", true],
  ["Fresh Bread Preorder $6", "Business", "Liked · Feb 4 · 8:00 AM", images.market, "Stone Arch Market", true],
  ["Need Ladder Borrow $0", "Request", "Liked · Feb 4 · 6:15 PM", images.boxes, "North Loop", true],
  ["Studio Sublet $350/mo", "Sale", "Liked · Feb 5 · 9:00 AM", images.studio, "Warehouse District", true],
  ["Weekend Ride Share $8", "Request", "Liked · Feb 5 · 2:45 PM", images.bike, "St. Anthony Main", true],
  ["Pet Sitting $40/night", "Gig", "Liked · Feb 6 · 10:00 AM", images.dog, "Gold Medal Park", true],
  ["Community Garden Signups $5", "Announcement", "Liked · Feb 6 · 6:00 PM", images.cleanup, "West River Park", true],
  ["Vintage Camera $120", "Sale", "Liked · Feb 7 · 12:30 PM", images.art, "Nicollet Mall", true],
  ["Open Mic Cover $7", "Event", "Liked · Feb 7 · 8:30 PM", images.openMic, "Barley & Grain", true],
  ["Vintage Bike", "Sale", "Expired", images.bike, "North Loop Vintage Garage", false],
  ["Community Cleanup", "Event", "Expired", images.cleanup, "West River Park", false],
  ["Coffee Crawl $12", "Event", "Expired · Jan 20 · 10:00 AM", images.coffeeShop, "Mill City", false],
  ["Snowblower Rental $25", "Sale", "Expired · Jan 18 · 8:00 AM", images.boxes, "Loring Park", false],
  ["Yard Cleanup $30", "Gig", "Expired · Jan 17 · 4:30 PM", images.cleanup, "Cedar Riverside", false],
  ["Lost Wallet Alert $20 Reward", "Alert", "Expired · Jan 16 · 7:45 PM", images.market, "North Loop", false],
  ["Bike Tune-Up $40", "Gig", "Expired · Jan 15 · 2:00 PM", images.bike, "Riverfront Bike Co.", false],
  ["Neighborhood Swap $0", "General", "Expired · Jan 14 · 11:00 AM", images.market, "Boom Island Park", false],
  ["Pottery Class $18", "Event", "Expired · Jan 13 · 6:30 PM", images.studio, "Northeast Arts Center", false],
  ["Dog Adoption Fair $5", "Event", "Expired · Jan 12 · 1:00 PM", images.dog, "Minneapolis Animal Shelter", false],
  ["Pop-up Vendor Booth $60", "Business", "Expired · Jan 11 · 9:00 AM", images.market, "Mill City Hall", false],
  ["Parking Spot Rental $75", "Sale", "Expired · Jan 10 · 5:00 PM", images.boxes, "North Loop", false],
] as const;

function slugify(value: string) {
  return value
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "");
}

const likePosts: SeedPost[] = likedRows.map(
  ([title, type, statusLabel, imageUrl, location, isActive]) => ({
    id: `liked-${isActive ? "active" : "expired"}-${slugify(title)}`,
    ownerId: communityProfileId,
    title,
    type,
    displayTime: statusLabel,
    location,
    address: "Address shared in post",
    description: "Liked post details appear here. Open the full post for updates.",
    host: "Liked by you",
    status: isActive ? "active" : "expired",
    imageUrls: [imageUrl],
  }),
);

const posts = [...publicPosts, ...profileActivePosts, ...profilePastPosts, ...likePosts];
const postIds = posts.map((post) => post.id);

async function main() {
  await prisma.profile.upsert({
    where: { id: profileId },
    update: {
      authProviderId: "demo:avery-lin",
      email: "avery@example.com",
      displayName: "Avery Lin",
      handle: "averylin",
      avatarUrl: images.profile,
      joinedLabel: "Jan 2026",
    },
    create: {
      id: profileId,
      authProviderId: "demo:avery-lin",
      email: "avery@example.com",
      displayName: "Avery Lin",
      handle: "averylin",
      avatarUrl: images.profile,
      joinedLabel: "Jan 2026",
    },
  });
  await prisma.profile.upsert({
    where: { id: communityProfileId },
    update: {
      displayName: "Circa Community",
      handle: "circacommunity",
      avatarUrl: null,
      joinedLabel: "Jan 2026",
    },
    create: {
      id: communityProfileId,
      displayName: "Circa Community",
      handle: "circacommunity",
      joinedLabel: "Jan 2026",
    },
  });

  await prisma.like.deleteMany({ where: { postId: { in: postIds } } });
  await prisma.postImage.deleteMany({ where: { postId: { in: postIds } } });
  await prisma.post.deleteMany({ where: { id: { in: postIds } } });

  for (const post of posts) {
    await prisma.post.create({
      data: {
        id: post.id,
        ownerId: post.ownerId,
        title: post.title,
        type: post.type,
        description: post.description,
        address: post.address ?? "Address shared in post",
        location: post.location,
        lat: post.lat,
        lng: post.lng,
        displayTime: post.displayTime,
        host: post.host,
        price: post.price,
        rateAmount: post.rateAmount,
        rateDetail: post.rateDetail,
        status: post.status ?? "active",
        images: {
          create: post.imageUrls.map((url, index) => ({
            id: `${post.id}-image-${index}`,
            url,
            sortOrder: index,
          })),
        },
      },
    });
  }

  for (const [title, , statusLabel, , , isActive] of likedRows) {
    const postId = `liked-${isActive ? "active" : "expired"}-${slugify(title)}`;
    await prisma.like.create({
      data: {
        id: `like-${profileId}-${postId}`,
        profileId,
        postId,
        statusLabel,
        isActive,
      },
    });
  }

  console.log(`Seeded ${posts.length} posts and ${likedRows.length} likes.`);
}

main()
  .catch((error) => {
    console.error(error);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
