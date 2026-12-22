# check=skip=InvalidDefaultArgInFrom
# Keep Strimzi's Maven wrapper and Java major aligned with the operator.
ARG BASE_IMAGE
FROM ${BASE_IMAGE}
USER 0
RUN microdnf -y upgrade --setopt=install_weak_deps=0 && microdnf clean all
USER 1001
