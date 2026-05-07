# Circa API

Fastify + Prisma API for Circa's Neon Postgres data.

## Local Setup

1. Create `server/.env.local`:

   ```env
   DATABASE_URL="your Neon pooled connection string"
   PORT=8787
   FIREBASE_PROJECT_ID="your Firebase project ID"
   FIREBASE_CLIENT_EMAIL="your Firebase service account client email"
   FIREBASE_PRIVATE_KEY="your Firebase service account private key with \n line breaks"
   FIREBASE_STORAGE_BUCKET="your Firebase Storage bucket"
   ```

2. Install dependencies:

   ```sh
   npm install
   ```

3. Apply migrations and seed the current app data:

   ```sh
   npm run prisma:migrate
   npm run seed
   ```

4. Start the API:

   ```sh
   npm run dev
   ```

5. Run Flutter against the local API:

   ```sh
   flutter run --dart-define=CIRCA_API_BASE_URL=http://localhost:8787
   ```

   To enable Firebase Auth in Flutter, also pass your Firebase Web API key:

   ```sh
   flutter run \
     --dart-define=CIRCA_API_BASE_URL=http://localhost:8787 \
     --dart-define=FIREBASE_WEB_API_KEY=your-firebase-web-api-key
   ```

## Endpoints

- `GET /health`
- `GET /posts?type=&q=&lat=&lng=&radiusMiles=&ownerId=&likedBy=`
- `GET /posts/:id`
- `POST /posts` authenticated
- `PATCH /posts/:id` authenticated owner only
- `DELETE /posts/:id` authenticated owner only; archives the post
- `POST /posts/:id/images` authenticated owner only; stores Firebase Storage metadata
- `POST /posts/:id/like` authenticated
- `DELETE /posts/:id/like` authenticated
- `GET /me` authenticated
- `GET /profiles/:id`
- `GET /profiles/:id/posts`
- `GET /profiles/:id/likes`
