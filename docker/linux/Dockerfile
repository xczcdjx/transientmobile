FROM ubuntu:22.04
ARG APT_MIRROR=http://mirrors.aliyun.com/ubuntu

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    CI=true \
    GIT_LFS_SKIP_SMUDGE=1 \
    PUB_CACHE=/cache/pub \
    TRANSIENT_PACKAGING_CACHE=/cache/packaging \
    XDG_CONFIG_HOME=/cache/flutter-config \
    PATH=/cache/flutter/bin:${PATH}

RUN sed -i "s|http://archive.ubuntu.com/ubuntu|${APT_MIRROR}|g; s|http://security.ubuntu.com/ubuntu|${APT_MIRROR}|g" /etc/apt/sources.list \
    && apt-get -o Acquire::Retries=3 update \
    && apt-get -o Acquire::Retries=3 install -y --no-install-recommends \
      ca-certificates curl git git-lfs python3 rsync unzip xz-utils zip \
      clang cmake ninja-build pkg-config libgtk-3-dev libstdc++-12-dev \
      libglu1-mesa liblzma-dev libx11-dev libxi-dev libunwind-dev \
      libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev \
      dpkg-dev desktop-file-utils file libmpv1 squashfs-tools \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /workspace
COPY docker/linux/build.sh /usr/local/bin/build-transient-linux
RUN chmod +x /usr/local/bin/build-transient-linux
ENTRYPOINT ["/usr/local/bin/build-transient-linux"]
