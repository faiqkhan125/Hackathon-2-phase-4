## Builder stage
FROM node:20-alpine AS builder

WORKDIR /app

# Install build dependencies and cache node_modules in builder
COPY package*.json ./
RUN npm ci

# Copy source files (exclude .env via .dockerignore)
COPY . .

# Build the Next.js app (App Router)
RUN npm run build

## Runner stage (slim Debian base for smaller, compatible runtime)
# Note: `node:20-alpine-slim` is not an official tag; using `node:20-slim` for a small, stable runtime.
FROM node:20-slim

WORKDIR /app

# Create non-root user and group
RUN groupadd -g 1000 appgroup \
    && useradd -m -u 1000 -g appgroup appuser

# Copy package files and install only production deps
COPY package*.json ./
RUN npm ci --only=production --no-audit --no-fund

# Copy built assets and public files from builder
COPY --from=builder /app/.next ./.next
COPY --from=builder /app/public ./public
COPY --from=builder /app/next.config.js ./next.config.js

# If you have a custom server or next start script that needs other files, copy them
COPY --from=builder /app/package-lock.json ./package-lock.json

# Ensure permissions and use non-root user
RUN chown -R appuser:appgroup /app
USER appuser

ENV NODE_ENV=production

EXPOSE 3000

# Start Next.js production server
CMD ["npm", "start"]