# check=skip=InvalidDefaultArgInFrom
# Match the Python and Alpine versions in both stages. Ship only the wheels
# and the interpreter in the job that executes untrusted Python programs.
ARG BASE_IMAGE
FROM ${BASE_IMAGE}-dev AS builder
# Matplotlib publishes musllinux wheels for amd64 only. Keep the ARM64
# compiler in the builder and let pip use wheels wherever available.
RUN apk add --no-cache build-base pkgconf python-3.13-dev
COPY requirements.txt /opt/filament/requirements.txt
RUN python3 -m venv --without-pip /opt/venv && \
    python3 -m pip --python /opt/venv install --no-cache-dir --prefer-binary \
        --requirement /opt/filament/requirements.txt && \
    python3 -m pip --python /opt/venv check && mkdir /workspace

FROM ${BASE_IMAGE}
ENV PATH="/opt/venv/bin:${PATH}" \
    PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 MPLCONFIGDIR=/workspace/.matplotlib HOME=/workspace
COPY --from=builder /opt/venv /opt/venv
COPY --from=builder --chown=65532:65532 /workspace /workspace
COPY requirements.txt runner.py /opt/filament/
USER 65532:65532
WORKDIR /workspace
ENTRYPOINT ["python", "/opt/filament/runner.py", "serve"]
