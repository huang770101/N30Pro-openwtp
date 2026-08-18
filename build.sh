#!/usr/bin/env bash
set -euo pipefail

# -------------------------------------------------
# 参数 / 环境变量（可在 GitHub Actions 中覆盖）
# -------------------------------------------------
# OpenWrt 目标分支/标签，官方 25.12 的 tag 名为 v25.12.0
OPENWRT_TAG="${OPENWRT_TAG:-v25.12.0}"
# TTL（如果你需要在云端 TFTP 脚本里使用，可自行修改）
TTL_VALUE="${TTL_VALUE:-64}"
# 工作目录（GitHub Runner 的 /github/workspace）
WORKDIR="${GITHUB_WORKSPACE:-$(pwd)}"
# 目标源码目录
SRC_DIR="${WORKDIR}/openwrt"

# -------------------------------------------------
# 1. 克隆官方 OpenWrt 25.12（浅克隆、只取 tag）
# -------------------------------------------------
if [ -d "${SRC_DIR}" ]; then
    echo "=== Clean existing source dir ==="
    rm -rf "${SRC_DIR}"
fi
git clone --depth 1 --branch "${OPENWRT_TAG}" https://github.com/openwrt/openwrt.git "${SRC_DIR}"
cd "${SRC_DIR}"

# -------------------------------------------------
# 2. 复制我们在仓库根目录准备好的 feeds / config
# -------------------------------------------------
cp "${WORKDIR}/feeds.conf.default"     ./feeds.conf.default
cp "${WORKDIR}/.config"                ./.config

# -------------------------------------------------
# 3. 更新 & 安装 feeds（只会拉取官方 core feeds）
# -------------------------------------------------
./scripts/feeds update -a
./scripts/feeds install -a

# -------------------------------------------------
# 4. 让 .config 生效（会自动拉上所有依赖的子包）
# -------------------------------------------------
make defconfig

# -------------------------------------------------
# 5. 下载所有源码（加速使用国内镜像，可自行配置）
# -------------------------------------------------
# 如需国内加速，可在这里打开（自行替换成您可访问的镜像）：
# export OPENWRT_MIRROR="https://mirrors.tuna.tsinghua.edu.cn/openwrt/"
make download -j$(nproc) V=s || true   # 部分包可能已经在缓存里，忽略错误

# -------------------------------------------------
# 6. 编译（大分区 factory 镜像）
# -------------------------------------------------
make -j$(nproc) V=s

# -------------------------------------------------
# 7. 编译完成后把产物复制到工作区根目录（方便 Action 上传）
# -------------------------------------------------
OUT_DIR="${WORKDIR}/output"
mkdir -p "${OUT_DIR}"
# 常规路径：bin/targets/<arch>/<subtarget>/*.bin
find bin -type f -name "*factory.bin" -exec cp {} "${OUT_DIR}/" \;
echo "=== Build finished, artifacts are in ${OUT_DIR} ==="
