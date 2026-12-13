# syntax=docker/dockerfile:1
FROM node:26-slim

ENV NODE_ENV=production
WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

COPY server.js express.js ./
COPY endpoints ./endpoints
COPY util ./util

USER node
EXPOSE 8081
ENV PORT=8081
CMD ["node", "server.js"]
