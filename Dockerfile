FROM node:22-alpine
WORKDIR /app
COPY server.mjs chain.mjs package.json ./
COPY public ./public
ENV PORT=8080 DATA_DIR=/data
CMD ["node","server.mjs"]
