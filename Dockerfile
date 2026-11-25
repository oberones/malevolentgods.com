FROM node:24.22.3-alpine AS development
RUN apk add --no-cache 'libcrypto3>=3.5.9-r1' 'libssl3>=3.5.9-r1' 'zlib>=1.4-r0'
WORKDIR /app
COPY package.json ./
RUN npm install --global "$(node -p 'require("./package.json").packageManager')"

FROM development AS build
COPY package-lock.json ./
RUN npm ci

COPY . .
RUN npm run build

FROM nginx:1.31.10-alpine-slim AS runtime
# The production Compose health check uses curl.
RUN apk add --no-cache curl 'libcrypto3>=3.5.9-r1' 'libssl3>=3.5.9-r1' 'zlib>=1.4-r0'
COPY docker/nginx/default.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist /usr/share/nginx/html
# Public assets can retain restrictive permissions from the build host.
RUN chmod -R a+rX /usr/share/nginx/html

# Run the master and workers without root; only runtime state needs write access.
RUN sed -i '/^user /d; s|^pid .*;|pid /tmp/nginx.pid;|' /etc/nginx/nginx.conf \
    && chown -R nginx:nginx /var/cache/nginx
USER nginx:nginx

EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
