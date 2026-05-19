# ─────────────────────────────────────────────────────────────────────────────
# Backstage — Multi-stage Docker build (compatible, sin BuildKit cache mounts)
# Basado en el Dockerfile oficial de Backstage
# Ref: https://backstage.io/docs/deployment/docker/
#
# Uso (desde la raíz del proyecto):
#   docker image build -f infrastructure/Dockerfile -t ficohsa-backstage:local .
# ─────────────────────────────────────────────────────────────────────────────

# ── Stage 1: Extraer package.json de cada paquete del monorepo ───────────────
FROM node:22-bookworm-slim AS packages

WORKDIR /app

COPY backstage.json package.json yarn.lock ./
COPY .yarn ./.yarn
COPY .yarnrc.yml ./
COPY packages packages
COPY plugins plugins

# Eliminar todo excepto package.json para cachear el yarn install
RUN find packages plugins \! -name "package.json" -mindepth 2 -maxdepth 2 -exec rm -rf {} \+

# ── Stage 2: Instalar dependencias y compilar ─────────────────────────────────
FROM node:22-bookworm-slim AS build

ENV PYTHON=/usr/bin/python3

# Dependencias de sistema para node-gyp y native modules
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      python3 g++ build-essential curl && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /app
RUN chown node:node /app
USER node

# Copiar skeleton de dependencias desde stage 1
COPY --from=packages --chown=node:node /app .

# Instalar todas las dependencias (dev + prod)
RUN yarn install --immutable

# Copiar el código fuente completo
COPY --chown=node:node . .

# Compilar TypeScript y construir el backend
RUN yarn --cwd packages/backend build

# Extraer skeleton y bundle para el stage final
RUN mkdir packages/backend/dist/skeleton packages/backend/dist/bundle \
    && tar xzf packages/backend/dist/skeleton.tar.gz -C packages/backend/dist/skeleton \
    && tar xzf packages/backend/dist/bundle.tar.gz -C packages/backend/dist/bundle

# ── Stage 3: Imagen final de producción ──────────────────────────────────────
FROM node:22-bookworm-slim

ENV PYTHON=/usr/bin/python3
ENV NODE_ENV=production
ENV NODE_OPTIONS="--no-node-snapshot"

# Dependencias de sistema mínimas para runtime
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
      python3 g++ build-essential curl && \
    rm -rf /var/lib/apt/lists/*

# Ejecutar como usuario no-root
WORKDIR /app
RUN chown node:node /app
USER node

# Copiar archivos de Yarn
COPY --from=build --chown=node:node /app/.yarn ./.yarn
COPY --from=build --chown=node:node /app/.yarnrc.yml ./
COPY --from=build --chown=node:node /app/backstage.json ./

# Copiar skeleton de dependencias y yarn.lock/package.json
COPY --from=build --chown=node:node \
    /app/yarn.lock \
    /app/package.json \
    /app/packages/backend/dist/skeleton/ \
    ./

# Instalar solo dependencias de producción
RUN yarn workspaces focus --all --production && yarn cache clean

# Copiar el bundle compilado del backend
COPY --from=build --chown=node:node /app/packages/backend/dist/bundle/ ./

EXPOSE 7007

HEALTHCHECK --interval=15s --timeout=10s --start-period=60s --retries=8 \
    CMD curl -f http://localhost:7007/healthcheck || exit 1

CMD ["node", "packages/backend", "--config", "app-config.yaml"]
