FROM mirror.gcr.io/library/node:22-alpine AS frontend-builder

WORKDIR /app/admin-ui
COPY admin-ui/package.json admin-ui/pnpm-lock.yaml admin-ui/.npmrc admin-ui/pnpm-workspace.yaml ./
RUN npm install -g pnpm
RUN pnpm install --frozen-lockfile
COPY admin-ui ./
RUN pnpm build

FROM mirror.gcr.io/library/rust:1.92-alpine AS builder

RUN apk add --no-cache musl-dev perl make
ENV CARGO_BUILD_JOBS=1
RUN rustup component add rustfmt

WORKDIR /app
COPY Cargo.toml Cargo.lock* ./
COPY src ./src
COPY --from=frontend-builder /app/admin-ui/dist /app/admin-ui/dist

RUN cargo fmt
RUN --mount=type=cache,target=/usr/local/cargo/registry \
    --mount=type=cache,target=/tmp/cargo-target \
    CARGO_TARGET_DIR=/tmp/cargo-target cargo test --no-default-features anthropic::converter::tests && \
    CARGO_TARGET_DIR=/tmp/cargo-target cargo build --release --no-default-features && \
    cp /tmp/cargo-target/release/kiro-rs /app/kiro-rs

FROM mirror.gcr.io/library/alpine:3.21

RUN apk add --no-cache ca-certificates

WORKDIR /app
COPY --from=builder /app/kiro-rs /app/kiro-rs

VOLUME ["/app/config"]

EXPOSE 8990

CMD ["./kiro-rs", "-c", "/app/config/config.json", "--credentials", "/app/config/credentials.json"]
