#!/usr/bin/env bash
# 一键把系统时区改成 Asia/Taipei
# macOS / Linux 通用

set -e

if [[ "$OSTYPE" == "darwin"* ]]; then
    echo "macOS: 改时区为 Asia/Taipei..."
    sudo systemsetup -settimezone Asia/Taipei
    echo "✓ 系统时区已改"
    echo
    echo "⚠ 重要:还需要手动完成以下步骤,否则 Wi-Fi 定位会把时区拉回上海:"
    echo "  系统设置 → 隐私与安全性 → 定位服务 → 系统服务 → 关闭「设定时区」"
    echo
    echo "验证:"
    readlink /etc/localtime
    if command -v node &>/dev/null; then
        node -e "console.log('Node.js sees:', Intl.DateTimeFormat().resolvedOptions().timeZone)"
    fi

elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
    echo "Linux: 改时区为 Asia/Taipei..."
    sudo timedatectl set-timezone Asia/Taipei
    echo "✓ 完成"
    echo
    echo "验证:"
    timedatectl show --property=Timezone --value
    if command -v node &>/dev/null; then
        node -e "console.log('Node.js sees:', Intl.DateTimeFormat().resolvedOptions().timeZone)"
    fi
else
    echo "不支持的操作系统: $OSTYPE"
    echo "Windows 用户请通过: 设置 → 时间和语言 → 日期和时间 → 手动设置时区为 Taipei"
    exit 1
fi
