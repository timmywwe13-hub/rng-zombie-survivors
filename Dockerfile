# Root Dockerfile for the co-op relay (used by Railway when the service Root
# Directory is left at the repo root). Build context is the repo root, so copy
# from relay/. Locally: docker build -t rng-coop-relay .
FROM node:20-alpine
WORKDIR /app
COPY relay/package.json relay/package-lock.json* ./
RUN npm install --omit=dev
COPY relay/server.js ./
ENV PORT=8787
EXPOSE 8787
CMD ["node", "server.js"]
