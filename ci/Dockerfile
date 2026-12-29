# Build, lint and test tools. No privileges are necessary.
# CORE has its own image: it needs more privileges.
FROM docker.io/library/debian:13.2-slim

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      clang-format \
      clang-tidy \
      gcc \
      libc6-dev \
      make \
      python3 \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /work
