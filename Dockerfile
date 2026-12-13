# syntax=docker/dockerfile:1
FROM node:26-slim AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

FROM node:26-slim
# Pick up Debian security fixes newer than the base image, and drop npm/
# corepack: the app never uses them at runtime and they carry their own CVEs.
RUN apt-get update \
 && apt-get -y upgrade \
 && rm -rf /var/lib/apt/lists/* \
 && rm -rf /usr/local/lib/node_modules /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack

ENV NODE_ENV=production PORT=8081
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY package.json server.js express.js ./
COPY endpoints ./endpoints
COPY util ./util

USER node
EXPOSE 8081
CMD ["node", "server.js"]
