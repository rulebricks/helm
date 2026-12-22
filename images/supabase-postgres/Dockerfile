# check=skip=InvalidDefaultArgInFrom
# Apply security updates from the image's own Alpine branch. Supabase ships
# PostgreSQL and its extensions in a separate, version-coupled Nix closure.
ARG BASE_IMAGE
FROM ${BASE_IMAGE}
RUN apk upgrade --no-cache
