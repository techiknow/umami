ARG NODE_IMAGE_VERSION="22.23.4-alpine"
ARG PNPM_VERSION="12.3.4"
# Keep in sync with the prisma/@prisma/* versions in package.json
ARG PRISMA_VERSION="7.10.0"

# Install dependencies only when needed
FROM node:${NODE_IMAGE_VERSION} AS deps
ARG PNPM_VERSION

# Check https://github.com/nodejs/docker-node/tree/b4117f9333da4138b03a546ec926ef50a31506c3#nodealpine to understand why libc6-compat might be needed.
RUN apk add --no-cache libc6-compat
WORKDIR /app
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
# Workspace packages (@umami/api-client, @umami/mcp) must be present for a frozen install.
COPY packages/api-client/package.json ./packages/api-client/
COPY packages/mcp/package.json ./packages/mcp/
COPY packages/mcp/bin ./packages/mcp/bin/
RUN npm install -g pnpm@${PNPM_VERSION}

RUN printf 'strictDepBuilds: false\n' >> pnpm-workspace.yaml

RUN --mount=type=cache,id=pnpm-store,target=/root/.local/share/pnpm/store \
    pnpm install --frozen-lockfile

# Rebuild the source code only when needed
FROM node:${NODE_IMAGE_VERSION} AS builder
ARG PNPM_VERSION
WORKDIR /app
# build:openapi shells out to pnpm, so the builder stage needs it too
RUN npm install -g pnpm@${PNPM_VERSION}
COPY --from=deps /app/node_modules ./node_modules
COPY --from=deps /app/packages/api-client/node_modules ./packages/api-client/node_modules
COPY --from=deps /app/packages/mcp/node_modules ./packages/mcp/node_modules
COPY . .
COPY docker/proxy.ts ./src

ARG BASE_PATH
ARG SKIP_BUILD_GEO=
ARG GEO_DATABASE_URL=
ARG MAXMIND_LICENSE_KEY=

ENV BASE_PATH=$BASE_PATH
ENV SKIP_BUILD_GEO=$SKIP_BUILD_GEO
ENV GEO_DATABASE_URL=$GEO_DATABASE_URL
ENV MAXMIND_LICENSE_KEY=$MAXMIND_LICENSE_KEY
ENV DISABLE_TELEMETRY=1
ENV NEXT_TELEMETRY_DISABLED=1

ARG GIT_HASH
ENV GIT_HASH=${GIT_HASH}

RUN DATABASE_URL="postgresql://user:pass@localhost:5432/dummy" pnpm build:docker \
    && (test -n "$SKIP_BUILD_GEO" || test -s /app/geo/GeoLite2-City.mmdb \
        || (echo "ERROR: GeoLite2-City.mmdb missing after build" && exit 1))

# Production image, copy all the files and run next
FROM node:${NODE_IMAGE_VERSION} AS runner
WORKDIR /app

ARG NODE_OPTIONS
ARG PNPM_VERSION
ARG PRISMA_VERSION

ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1
ENV DISABLE_TELEMETRY=1
ENV DISABLE_UPDATES=1
ENV PRIVATE_MODE=1
ENV NODE_OPTIONS=$NODE_OPTIONS

# Bootstrap pnpm with the bundled npm, then remove npm in the same layer so the
# vulnerable packages vendored inside the npm CLI are not shipped in the final
# image. pnpm is the only package manager needed at build and runtime.
RUN set -x \
    && addgroup --system --gid 1001 nodejs \
    && adduser --system --uid 1001 nextjs \
    && apk add --no-cache dumb-init curl libc6-compat \
    && mkdir -p /app/.next/cache /app/data \
    && chown -R nextjs:nodejs /app/.next/cache /app/data \
    && npm install -g pnpm@${PNPM_VERSION} \
    && rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx

RUN echo {} > package.json

# Apply the shared security overrides to the runner's separate dependency install.
COPY pnpm-workspace.yaml /tmp/pnpm-workspace.yaml
RUN printf "allowBuilds:\n  '@prisma/engines': true\n  prisma: false\nverifyDepsBeforeRun: false\n" > pnpm-workspace.yaml \
    && awk '/^overrides:/{f=1;print;next} f&&/^[^ #]/{f=0} f' /tmp/pnpm-workspace.yaml >> pnpm-workspace.yaml \
    && rm /tmp/pnpm-workspace.yaml

# Script dependencies
RUN pnpm add npm-run-all dotenv chalk semver \
    prisma@${PRISMA_VERSION} \
    @prisma/client@${PRISMA_VERSION} \
    @prisma/adapter-pg@${PRISMA_VERSION}

# Assert the @prisma/engines postinstall actually downloaded the engine
# binaries. If pnpm blocked the build script (e.g. allowBuilds not honored by
# the installed pnpm version), prisma would try to download engines at runtime
# as the non-root user and fail with a permissions error.
RUN ls node_modules/.pnpm/@prisma+engines@${PRISMA_VERSION}/node_modules/@prisma/engines/*engine* \
    || (echo "ERROR: Prisma engine binaries missing - @prisma/engines postinstall was blocked" && exit 1)

COPY --from=builder --chown=nextjs:nodejs /app/public ./public
COPY --from=builder /app/prisma ./prisma
COPY --from=builder /app/prisma.config.ts ./prisma.config.ts
COPY --from=builder /app/scripts ./scripts
COPY --from=builder /app/generated ./generated
COPY --from=builder --chown=nextjs:nodejs /app/geo ./geo

# Automatically leverage output traces to reduce image size
# https://nextjs.org/docs/advanced-features/output-file-tracing
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

USER nextjs

ENV HOST=0.0.0.0
ENV HOSTNAME=0.0.0.0
ENV PORT=3000

EXPOSE ${PORT}

HEALTHCHECK --interval=10s --timeout=5s --start-period=20s --retries=5 \
    CMD curl -fsS "http://127.0.0.1:${PORT:-3000}/api/heartbeat"

ENTRYPOINT ["dumb-init", "--"]
CMD ["sh", "scripts/start-docker.sh"]
