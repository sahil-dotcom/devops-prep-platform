FROM node:24-alpine3.25 AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN --mount=type=cache,target=/root/.npm npm ci
COPY . .
RUN npm run build

FROM node:24-alpine3.25 AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN --mount=type=cache,target=/root/.npm npm ci --omit=dev

# The runtime is node alone: no npm, yarn or npm cache. Same Alpine as the node image, so its libstdc++ matches.
FROM alpine:3.25
RUN apk add --no-cache libstdc++
COPY --from=deps /usr/local/bin/node /usr/local/bin/node
WORKDIR /app
ENV NODE_ENV=production HOST=0.0.0.0 PORT=3300 DB_PATH=/app/data/progress.db
COPY package.json ./
COPY --from=deps /app/node_modules ./node_modules
COPY server ./server
COPY --from=build /app/dist ./dist
# Static binaries called per keystroke batch; never `docker run` per validation (4 to 20 s).
COPY --from=hadolint/hadolint:v2.16.1-alpine /bin/hadolint /usr/local/bin/hadolint
COPY --from=ghcr.io/terraform-linters/tflint:v0.66.0 /usr/local/bin/tflint /usr/local/bin/tflint
COPY --from=rhysd/actionlint:1.7.12 /usr/local/bin/actionlint /usr/local/bin/actionlint
# Runs as root on purpose: it drives the host Docker socket to manage sandboxes (ADR 0002).
CMD ["node", "server/main.ts"]
