FROM node:22-alpine

WORKDIR /app
COPY package.json ./
RUN npm install --omit=dev
COPY server.js telemetry.js index.html ./
COPY css/ ./css/
COPY js/ ./js/
COPY data/ ./data/
COPY assets/ ./assets/

EXPOSE 8080 9464

CMD ["node", "server.js"]