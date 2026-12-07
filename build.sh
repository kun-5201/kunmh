#!/bin/bash
# 本地编译：需要先装好 Theos
# Mac/Linux: https://theos.dev/docs/installation
set -e

if [ -z "$THEOS" ]; then
  if [ -d "$HOME/theos" ]; then
    export THEOS="$HOME/theos"
  else
    echo "没找到 Theos，先设置 export THEOS=/你的/theos/路径"
    exit 1
  fi
fi

make clean
make package FINALPACKAGE=1

echo "---"
echo "编译完成，产物："
ls -lh packages/*.deb
