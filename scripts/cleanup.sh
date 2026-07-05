#!/usr/bin/env bash
# ============================================================================
# AI 编码工具防封 - 交互式清理脚本
# 逐项询问是否清理检测到的残留,不会盲改配置
# ============================================================================

set -u

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

ask() {
    local prompt="$1"
    local default="${2:-N}"
    local reply
    read -r -p "$(echo -e "${YELLOW}?${NC} $prompt [y/N] ")" reply
    reply="${reply:-$default}"
    [[ "$reply" =~ ^[Yy]$ ]]
}

info()    { echo -e "${BLUE}ℹ${NC} $1"; }
success() { echo -e "${GREEN}✓${NC} $1"; }
skip()    { echo -e "  ${YELLOW}跳过${NC}"; }

section() {
    echo
    echo -e "${BOLD}${BLUE}== $1 ==${NC}"
}

echo -e "${BOLD}AI 编码工具防封 - 交互式清理${NC}"
echo "这个脚本会逐项询问是否清理检测到的残留,不会静默改动。"
echo

# ============================================================================
# 1. 清理环境变量残留(仅提示,因为 unset 只对子 shell 生效)
# ============================================================================
section "1. 当前 shell 环境变量"

PROXY_ENV_VARS=$(env | grep -iE "^(HTTP|HTTPS|ALL|SOCKS)_PROXY=" | cut -d= -f1 || true)
if [[ -n "$PROXY_ENV_VARS" ]]; then
    echo "发现代理环境变量:"
    echo "$PROXY_ENV_VARS" | sed 's/^/    /'
    echo
    echo "请手动运行以下命令清理(unset 在子 shell 中执行无效):"
    for VAR in $PROXY_ENV_VARS; do
        echo -e "    ${BOLD}unset $VAR${NC}"
    done
else
    success "当前 shell 无代理环境变量"
fi

ANTHROPIC_BASE=$(env | grep -E "^ANTHROPIC_BASE_URL=" || true)
if [[ -n "$ANTHROPIC_BASE" ]]; then
    echo
    echo "发现 ANTHROPIC_BASE_URL 设置:"
    echo "    $ANTHROPIC_BASE"
    echo
    echo "如果不需要中转,请运行: ${BOLD}unset ANTHROPIC_BASE_URL${NC}"
fi

# ============================================================================
# 2. Shell 启动文件
# ============================================================================
section "2. Shell 启动文件"

for RC in ~/.zshrc ~/.bashrc ~/.profile ~/.zshenv ~/.bash_profile; do
    if [[ -f "$RC" ]]; then
        MATCHES=$(grep -nE "(HTTP|HTTPS|ALL|SOCKS)_PROXY|ANTHROPIC_BASE_URL" "$RC" 2>/dev/null | grep -v "^[^:]*:[[:space:]]*#" || true)
        if [[ -n "$MATCHES" ]]; then
            echo
            info "$RC 中发现:"
            echo "$MATCHES" | sed 's/^/    /'
            if ask "备份并注释掉这些行?"; then
                BACKUP="${RC}.antiban-backup-$(date +%Y%m%d-%H%M%S)"
                cp "$RC" "$BACKUP"
                # 注释掉匹配行
                sed -i.tmp -E 's|^([[:space:]]*)(export[[:space:]]+(HTTP|HTTPS|ALL|SOCKS)_PROXY.*)|\1# \2  # commented by ai-coding-anti-ban|' "$RC"
                sed -i.tmp -E 's|^([[:space:]]*)(export[[:space:]]+ANTHROPIC_BASE_URL.*)|\1# \2  # commented by ai-coding-anti-ban|' "$RC"
                rm -f "${RC}.tmp"
                success "已备份到 $BACKUP 并注释相关行"
                info "重新加载:source $RC"
            else
                skip
            fi
        fi
    fi
done

# ============================================================================
# 3. npm / git 配置
# ============================================================================
section "3. 工具链配置"

if command -v npm &>/dev/null; then
    NPM_PROXY=$(npm config get proxy 2>/dev/null)
    NPM_HTTPS_PROXY=$(npm config get https-proxy 2>/dev/null)

    if [[ "$NPM_PROXY" != "null" && "$NPM_PROXY" != "undefined" && -n "$NPM_PROXY" ]]; then
        info "npm proxy = $NPM_PROXY"
        if ask "删除 npm proxy?"; then
            npm config delete proxy && success "已删除"
        else
            skip
        fi
    fi

    if [[ "$NPM_HTTPS_PROXY" != "null" && "$NPM_HTTPS_PROXY" != "undefined" && -n "$NPM_HTTPS_PROXY" ]]; then
        info "npm https-proxy = $NPM_HTTPS_PROXY"
        if ask "删除 npm https-proxy?"; then
            npm config delete https-proxy && success "已删除"
        else
            skip
        fi
    fi
fi

if command -v git &>/dev/null; then
    GIT_HTTP=$(git config --global --get http.proxy 2>/dev/null || echo "")
    GIT_HTTPS=$(git config --global --get https.proxy 2>/dev/null || echo "")

    if [[ -n "$GIT_HTTP" ]]; then
        info "git http.proxy = $GIT_HTTP"
        if ask "删除 git http.proxy?"; then
            git config --global --unset http.proxy && success "已删除"
        else
            skip
        fi
    fi

    if [[ -n "$GIT_HTTPS" ]]; then
        info "git https.proxy = $GIT_HTTPS"
        if ask "删除 git https.proxy?"; then
            git config --global --unset https.proxy && success "已删除"
        else
            skip
        fi
    fi
fi

# ============================================================================
# 4. Claude Code settings.json
# ============================================================================
section "4. Claude Code settings.json"

CLAUDE_SETTINGS="$HOME/.claude/settings.json"
if [[ -f "$CLAUDE_SETTINGS" ]]; then
    if grep -qE "(ANTHROPIC_BASE_URL|proxy)" "$CLAUDE_SETTINGS" 2>/dev/null; then
        echo
        info "$CLAUDE_SETTINGS 内容:"
        cat "$CLAUDE_SETTINGS" | sed 's/^/    /'
        echo
        info "建议手动编辑此文件,移除 env.ANTHROPIC_BASE_URL 字段"
        if ask "打开编辑器?"; then
            "${EDITOR:-nano}" "$CLAUDE_SETTINGS"
        fi
    else
        success "settings.json 无需清理"
    fi
fi

# ============================================================================
# 5. 时区设置
# ============================================================================
section "5. 时区设置"

if [[ "$OSTYPE" == "darwin"* ]]; then
    TZ_SYS=$(readlink /etc/localtime 2>/dev/null | sed 's|.*zoneinfo/||')
    if [[ "$TZ_SYS" == "Asia/Shanghai" || "$TZ_SYS" == "Asia/Urumqi" ]]; then
        info "macOS 系统时区: $TZ_SYS  (命中检测名单)"
        if ask "改为 Asia/Taipei?(需要 sudo 密码)"; then
            sudo systemsetup -settimezone Asia/Taipei && success "已改为 Asia/Taipei"
            info "重要:还需要手动关闭 系统设置 → 隐私与安全性 → 定位服务 → 系统服务 → 设定时区"
            info "     否则 Wi-Fi 定位会把时区拉回上海"
        fi
    else
        success "时区: $TZ_SYS"
    fi
elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
    TZ_SYS=$(timedatectl show --property=Timezone --value 2>/dev/null || cat /etc/timezone 2>/dev/null)
    if [[ "$TZ_SYS" == "Asia/Shanghai" || "$TZ_SYS" == "Asia/Urumqi" ]]; then
        info "Linux 系统时区: $TZ_SYS"
        if ask "改为 Asia/Taipei?(需要 sudo 密码)"; then
            sudo timedatectl set-timezone Asia/Taipei && success "已改为 Asia/Taipei"
        fi
    else
        success "时区: $TZ_SYS"
    fi
fi

# ============================================================================
# 6. Claude Code 版本升级
# ============================================================================
section "6. Claude Code 版本"

if command -v claude &>/dev/null; then
    CLAUDE_VER=$(claude --version 2>/dev/null | head -1)
    info "当前版本: $CLAUDE_VER"
    VERSION_NUM=$(echo "$CLAUDE_VER" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
    if [[ -n "$VERSION_NUM" ]]; then
        REQUIRED="2.1.197"
        if [[ "$(printf '%s\n' "$REQUIRED" "$VERSION_NUM" | sort -V | head -n1)" != "$REQUIRED" ]]; then
            if ask "升级到最新版(客户端检测已回滚)?"; then
                npm install -g @anthropic-ai/claude-code@latest && success "已升级"
            fi
        else
            success "版本 $VERSION_NUM 已经是安全版本"
        fi
    fi
fi

echo
echo -e "${BOLD}${GREEN}清理完成${NC}"
echo "建议重新运行 ${BOLD}bash scripts/check.sh${NC} 验证结果"
