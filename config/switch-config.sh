#!/bin/bash
# 在「安装用配置」与「显卡装好后配置」之间切换 OpenCore 的 config.plist
# 用法： ./switch-config.sh install | gpu | status
# 可选： ESP=/Volumes/MACEFI/EFI/OC ./switch-config.sh install
set -euo pipefail
OCDIR="${ESP:-/Volumes/MACEFI/EFI/OC}"
TS=$(date +%Y%m%d-%H%M%S)

case "${1:-status}" in
  install|gpu)
    SRC="$OCDIR/config-$1.plist"
    [ -f "$SRC" ] || { echo "缺少 $SRC"; exit 1; }
    if [ -f "$OCDIR/config.plist" ]; then
      cp "$OCDIR/config.plist" "$OCDIR/config.plist.bak-$TS"
      echo "已备份当前配置 → config.plist.bak-$TS"
    fi
    cp "$SRC" "$OCDIR/config.plist"
    echo "已切换到 $1 配置：$SRC → config.plist"
    echo "重启生效（OpenCore 只读 config.plist 这个名字）"
    ;;
  status)
    if cmp -s "$OCDIR/config.plist" "$OCDIR/config-install.plist"; then
      echo "当前 = 安装用配置（config-install）"
    elif cmp -s "$OCDIR/config.plist" "$OCDIR/config-gpu.plist"; then
      echo "当前 = 显卡装好后配置（config-gpu）"
    else
      echo "当前 config.plist 与两份模板都不一致（被单独改过）"
    fi
    ;;
  *) echo "用法： $0 install|gpu|status"; exit 1;;
esac
