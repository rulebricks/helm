# check=skip=InvalidDefaultArgInFrom
# Keep the upstream web application on the same Node major. The chart
# seeds the bundled UI using Node.
ARG BASE_IMAGE
ARG RUNTIME_IMAGE
FROM ${BASE_IMAGE} AS admin
# Pick up security fixes within the upstream dependency ranges only.
RUN npm update --omit=dev --ignore-scripts --no-audit --no-fund proxy-addr body-parser ws zod

FROM ${RUNTIME_IMAGE}
WORKDIR /app
COPY --from=admin --chown=1000:1000 /app/ ./
ENV NODE_ENV=production DEPLOYMENT_MODE=Web SERVER_BIND_HOST=0.0.0.0
EXPOSE 8080
CMD ["node", "apps/server/dist/index.js"]
