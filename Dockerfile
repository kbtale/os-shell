FROM debian:bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    nasm \
    binutils \
    grub-pc-bin \
    grub-common \
    xorriso \
    mtools \
    qemu-system-x86 \
    make \
    python3 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /workspace

CMD ["make", "iso"]
