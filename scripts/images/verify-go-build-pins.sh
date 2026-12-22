#!/usr/bin/env bash
set -euo pipefail

_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/images/common.sh
. "${_dir}/common.sh"
require_cmd yq
require_manifest

failed=0
for dockerfile in "${REPO_ROOT}"/images/*/Dockerfile; do
  [ -f "${dockerfile}" ] || continue
  grep -Eq 'go (get|install)' "${dockerfile}" || continue

  context="${dockerfile#${REPO_ROOT}/}"
  context="${context%/Dockerfile}"
  matches="$(grep -n '@latest' "${dockerfile}" || true)"
  if [ -n "${matches}" ]; then
    echo "error: unpinned Go dependency in ${context}/Dockerfile:" >&2
    printf '%s\n' "${matches}" >&2
    failed=1
  fi

  # Resolve module@${NAME_VERSION} and module@${NAME_VERSION:?required}
  # against the same build arguments that build.sh supplies.
  keys="$(grep -Eo '@\$\{[A-Z0-9_]+_VERSION' "${dockerfile}" | cut -c4- | sort -u || true)"
  [ -n "${keys}" ] || continue
  args="$(context="${context}" yq -r '.images[] | select(.context == strenv(context)) | .args' "${MANIFEST}")"
  for key in ${keys}; do
    pin="$(printf '%s\n' "${args}" | tr ' ' '\n' | grep "^${key}=" || true)"
    if ! [[ "${pin}" =~ ^${key}=v[0-9]+\.[0-9]+\.[0-9]+([-+][a-zA-Z0-9.+-]+)?$ ]]; then
      echo "error: ${context} needs one exact ${key} module version in ${MANIFEST}" >&2
      failed=1
    fi
  done
done

if [ "${failed}" -ne 0 ]; then
  echo "error: Go image builds must use reviewed, exact module versions" >&2
  exit 1
fi

echo "OK: Go module version arguments are pinned and Dockerfiles contain no @latest."
