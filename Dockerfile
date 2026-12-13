# syntax=docker/dockerfile:1.7

# ---- build stage: compile the emulator from source ----
# bookworm matches the glibc of the distroless debian12 runtime image below.
FROM rust:1-bookworm AS build

# Release tag (e.g. v1.0.1046) or branch of github.com/aws/aws-emulator to build.
ARG EMULATOR_REF=main
# Optional commit SHA. When set it takes precedence over the ref, so every
# architecture builds the same source (and the layer cache keys on the commit).
ARG EMULATOR_SHA=

RUN apt-get update \
 && apt-get install -y --no-install-recommends git build-essential pkg-config cmake clang \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /src
RUN if [ -n "${EMULATOR_SHA}" ]; then \
      git init -q . \
   && git remote add origin https://github.com/aws/aws-emulator.git \
   && git fetch --depth 1 origin "${EMULATOR_SHA}" \
   && git checkout -q FETCH_HEAD; \
    else \
      git clone --depth 1 --branch "${EMULATOR_REF}" https://github.com/aws/aws-emulator.git .; \
    fi

# The workspace has one crate per AWS service; keep the build lean:
# no debuginfo, no LTO, many codegen units (less RAM and disk, faster build).
ENV CARGO_PROFILE_RELEASE_DEBUG=0 \
    CARGO_PROFILE_RELEASE_LTO=off \
    CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16 \
    CARGO_PROFILE_RELEASE_STRIP=symbols \
    CARGO_INCREMENTAL=0

RUN --mount=type=cache,target=/usr/local/cargo/registry \
    --mount=type=cache,target=/src/target \
    EMULATOR_VERSION="${EMULATOR_REF}" \
    cargo build --release --locked -p aws-emulator-router \
 && cp target/release/aws-emulator /aws-emulator

# ---- runtime stage: distroless (glibc + libgcc, no shell, no package manager) ----
FROM gcr.io/distroless/cc-debian12:nonroot

COPY --from=build /aws-emulator /usr/local/bin/aws-emulator

# The emulator binds 127.0.0.1 by default, which is unreachable from outside a container.
ENV EMULATOR_BIND_ADDRESS=0.0.0.0
EXPOSE 9297
USER nonroot

# No HEALTHCHECK: the image has no shell or curl. Readiness endpoint: GET /__admin/health (HTTPS).
ENTRYPOINT ["/usr/local/bin/aws-emulator"]
