FROM node:24-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

FROM node:24-alpine
WORKDIR /app
ENV NODE_ENV=production HOST=0.0.0.0 PORT=3300 DB_PATH=/app/data/progress.db
COPY package.json package-lock.json ./
RUN npm ci --omit=dev
COPY server ./server
COPY --from=build /app/dist ./dist
# Static binaries called per keystroke batch; never `docker run` per validation (4 to 20 s).
COPY --from=hadolint/hadolint:v2.16.1-alpine /bin/hadolint /usr/local/bin/hadolint
COPY --from=ghcr.io/terraform-linters/tflint:v0.66.0 /usr/local/bin/tflint /usr/local/bin/tflint
# Runs as root on purpose: it drives the host Docker socket to manage sandboxes (ADR 0002).
CMD ["node", "server/main.ts"]
