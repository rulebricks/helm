# check=skip=InvalidDefaultArgInFrom
# Keep Supabase's compiled Next.js app and native modules on the same Node
# and glibc versions. Neither the compiler toolchain nor git is needed to serve it.
ARG BASE_IMAGE
ARG RUNTIME_IMAGE
FROM ${BASE_IMAGE} AS studio
# server.js calls process.loadEnvFile unconditionally. It needs the file,
# but all deployment-specific settings come from Helm. Discard the sample
# contents in the source stage, before copying anything to the runtime.
USER root
RUN set -eu; \
    cd /app; \
    test -f apps/studio/server.js; \
    test -f apps/studio/.env && test ! -L apps/studio/.env || exit 1; \
    : > apps/studio/.env; \
    test ! -s apps/studio/.env; \
    remaining="$(find . \( -name '.env' -o -name '.env.*' \) ! -path './apps/studio/.env' -print -quit)"; \
    test -z "$remaining" || { echo 'Unexpected dotenv file in Studio bundle' >&2; exit 1; }

FROM ${RUNTIME_IMAGE}
WORKDIR /app
COPY --from=studio --chown=1000:1000 /app/ ./
ENV PORT=3000
EXPOSE 3000
CMD ["node", "apps/studio/server.js"]
