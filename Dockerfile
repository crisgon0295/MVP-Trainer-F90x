FROM node:20-alpine AS base

WORKDIR /app
RUN npm install -g pnpm

# Install dependencies
FROM base AS deps
COPY package.json pnpm-lock.yaml ./
COPY prisma ./prisma
RUN pnpm install --frozen-lockfile

# Build the app
FROM base AS builder
COPY --from=deps /app/node_modules ./node_modules
COPY --from=deps /app/prisma ./prisma
COPY . .
COPY .env.example .env

RUN pnpm run build

# Production image, copy only necessary files
FROM base AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV PORT=3000
ENV HOSTNAME="0.0.0.0"

# Copy standalone output (includes server.js + minimal node_modules)
COPY --from=builder /app/.next/standalone ./
# Copy static assets (not included in standalone)
COPY --from=builder /app/.next/static ./.next/static
COPY --from=builder /app/public ./public
# Copy prisma and data for migrations/seeding
COPY --from=builder /app/prisma ./prisma
COPY --from=builder /app/data ./data
# Copy the full node_modules to ensure setup.sh has access to tsx, prisma, and other dependencies
COPY --from=builder /app/node_modules ./node_modules
COPY scripts /app/scripts
RUN chmod +x /app/scripts/setup.sh

ENTRYPOINT ["/app/scripts/setup.sh"]

EXPOSE 3000

CMD ["node", "server.js"]