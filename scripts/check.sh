#!/usr/bin/env bash
# ============================================================================
# AI 编码工具防封 - 一键诊断脚本
# 检查项:时区、代理残留、环境变量、各工具配置、Device ID 等
# 支持:macOS / Linux (Windows 用户请用 WSL 或参考 SKILL.md 手动检查)
# ============================================================================

set -u

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# 统计
ISSUES=0
WARNINGS=0
PASSED=0

pass()  { echo -e "  ${GREEN}✓${NC} $1"; ((PASSED++)); }
warn()  { echo -e "  ${YELLOW}⚠${NC} $1"; ((WARNINGS++)); }
fail()  { echo -e "  ${RED}✗${NC} $1"; ((ISSUES++)); }
info()  { echo -e "  ${BLUE}ℹ${NC} $1"; }

section() {
    echo
    echo -e "${BOLD}${BLUE}== $1 ==${NC}"
}

# ============================================================================
# 1. 时区检查
# ============================================================================
section "1. 系统时区"

if command -v node &>/dev/null; then
    TZ_JS=$(node -e "console.log(Intl.DateTimeFormat().resolvedOptions().timeZone)" 2>/dev/null)
    if [[ "$TZ_JS" == "Asia/Shanghai" || "$TZ_JS" == "Asia/Urumqi" ]]; then
        fail "Node.js 检测到时区: $TZ_JS  (命中 Claude Code L1 检测名单)"
        info "  改为 Asia/Taipei: 系统设置 → 通用 → 日期与时间"
    elif [[ "$TZ_JS" == "Asia/Taipei" ]]; then
        pass "Node.js 时区: $TZ_JS  (安全)"
    else
        warn "Node.js 时区: $TZ_JS  (非黑名单但也非推荐值)"
    fi
else
    warn "未安装 Node.js,跳过 Node 时区检查"
fi

# macOS 系统时区
if [[ "$OSTYPE" == "darwin"* ]]; then
    TZ_SYS=$(readlink /etc/localtime 2>/dev/null | sed 's|.*zoneinfo/||')
    if [[ "$TZ_SYS" == "Asia/Shanghai" || "$TZ_SYS" == "Asia/Urumqi" ]]; then
        fail "macOS 系统时区: $TZ_SYS"
    elif [[ "$TZ_SYS" == "Asia/Taipei" ]]; then
        pass "macOS 系统时区: $TZ_SYS"
    else
        info "macOS 系统时区: $TZ_SYS"
    fi
elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
    TZ_SYS=$(timedatectl show --property=Timezone --value 2>/dev/null || cat /etc/timezone 2>/dev/null)
    if [[ "$TZ_SYS" == "Asia/Shanghai" || "$TZ_SYS" == "Asia/Urumqi" ]]; then
        fail "Linux 系统时区: $TZ_SYS"
    elif [[ "$TZ_SYS" == "Asia/Taipei" ]]; then
        pass "Linux 系统时区: $TZ_SYS"
    else
        info "Linux 系统时区: $TZ_SYS"
    fi
fi

# ============================================================================
# 2. 系统代理设置(macOS)
# ============================================================================
section "2. 系统代理(应全为 0/未启用)"

if [[ "$OSTYPE" == "darwin"* ]] && command -v scutil &>/dev/null; then
    HTTP_ENABLE=$(scutil --proxy 2>/dev/null | awk '/HTTPEnable/ {print $NF; exit}')
    HTTPS_ENABLE=$(scutil --proxy 2>/dev/null | awk '/HTTPSEnable/ {print $NF; exit}')
    SOCKS_ENABLE=$(scutil --proxy 2>/dev/null | awk '/SOCKSEnable/ {print $NF; exit}')

    [[ "${HTTP_ENABLE:-0}" == "0" ]] && pass "HTTPEnable = 0" || fail "HTTPEnable = ${HTTP_ENABLE:-未知}  (关闭系统 HTTP 代理,改用 TUN 模式)"
    [[ "${HTTPS_ENABLE:-0}" == "0" ]] && pass "HTTPSEnable = 0" || fail "HTTPSEnable = ${HTTPS_ENABLE:-未知}  (关闭系统 HTTPS 代理)"
    [[ "${SOCKS_ENABLE:-0}" == "0" ]] && pass "SOCKSEnable = 0" || warn "SOCKSEnable = ${SOCKS_ENABLE:-未知}"
else
    info "非 macOS 或无 scutil,跳过系统代理检查"
fi

# ============================================================================
# 3. 环境变量代理残留
# ============================================================================
section "3. 环境变量中的代理配置"

PROXY_VARS=$(env | grep -iE "^(HTTP|HTTPS|ALL|NO|SOCKS)_PROXY=" || true)
if [[ -n "$PROXY_VARS" ]]; then
    fail "发现代理环境变量:"
    echo "$PROXY_VARS" | while IFS= read -r line; do
        echo "      $line"
    done
    info "  清理:unset HTTP_PROXY HTTPS_PROXY ALL_PROXY"
else
    pass "当前 shell 无代理环境变量"
fi

# ANTHROPIC / CLAUDE 相关环境变量(最关键)
ANTHROPIC_VARS=$(env | grep -iE "^(ANTHROPIC|CLAUDE)" || true)
if [[ -n "$ANTHROPIC_VARS" ]]; then
    echo
    echo "  Anthropic/Claude 相关环境变量:"
    echo "$ANTHROPIC_VARS" | while IFS= read -r line; do
        VAR_NAME=$(echo "$line" | cut -d= -f1)
        VAR_VAL=$(echo "$line" | cut -d= -f2-)
        if [[ "$VAR_NAME" == "ANTHROPIC_BASE_URL" ]]; then
            if [[ "$VAR_VAL" == *"api.anthropic.com"* || "$VAR_VAL" == *"bedrock"* || "$VAR_VAL" == *"vertex"* ]]; then
                pass "$line  (指向官方或云端)"
            else
                fail "$VAR_NAME=$VAR_VAL  (指向非官方端点,是主要检测触发条件!)"
            fi
        elif [[ "$VAR_NAME" == "ANTHROPIC_API_KEY" ]]; then
            info "$VAR_NAME=***(已设置,长度=${#VAR_VAL})"
        else
            info "$line"
        fi
    done
fi

# ============================================================================
# 4. Shell 启动文件里的硬编码代理
# ============================================================================
section "4. Shell 启动文件"

for RC in ~/.zshrc ~/.bashrc ~/.profile ~/.zshenv ~/.bash_profile; do
    if [[ -f "$RC" ]]; then
        MATCHES=$(grep -inE "(HTTP|HTTPS|ALL|SOCKS)_PROXY|ANTHROPIC_BASE_URL" "$RC" 2>/dev/null | grep -v "^[[:space:]]*#" || true)
        if [[ -n "$MATCHES" ]]; then
            fail "$RC 中发现代理/BASE_URL 配置:"
            echo "$MATCHES" | while IFS= read -r line; do
                echo "      $line"
            done
        fi
    fi
done
[[ $ISSUES -eq 0 ]] && pass "Shell 启动文件干净" || true

# ============================================================================
# 5. NPM / Yarn / Git 配置
# ============================================================================
section "5. 工具链代理配置"

if command -v npm &>/dev/null; then
    NPM_PROXY=$(npm config get proxy 2>/dev/null)
    NPM_HTTPS_PROXY=$(npm config get https-proxy 2>/dev/null)
    if [[ "$NPM_PROXY" != "null" && "$NPM_PROXY" != "undefined" && -n "$NPM_PROXY" ]]; then
        fail "npm proxy = $NPM_PROXY  (清理:npm config delete proxy)"
    else
        pass "npm 无代理配置"
    fi
    if [[ "$NPM_HTTPS_PROXY" != "null" && "$NPM_HTTPS_PROXY" != "undefined" && -n "$NPM_HTTPS_PROXY" ]]; then
        fail "npm https-proxy = $NPM_HTTPS_PROXY  (清理:npm config delete https-proxy)"
    fi
fi

if command -v git &>/dev/null; then
    GIT_HTTP=$(git config --global --get http.proxy 2>/dev/null || echo "")
    GIT_HTTPS=$(git config --global --get https.proxy 2>/dev/null || echo "")
    if [[ -n "$GIT_HTTP" ]]; then
        warn "git http.proxy = $GIT_HTTP  (若不需要,清理:git config --global --unset http.proxy)"
    fi
    if [[ -n "$GIT_HTTPS" ]]; then
        warn "git https.proxy = $GIT_HTTPS"
    fi
    [[ -z "$GIT_HTTP" && -z "$GIT_HTTPS" ]] && pass "git 无代理配置"
fi

# ============================================================================
# 6. Claude Code 配置文件
# ============================================================================
section "6. Claude Code 配置"

CLAUDE_SETTINGS="$HOME/.claude/settings.json"
if [[ -f "$CLAUDE_SETTINGS" ]]; then
    if grep -qE "(ANTHROPIC_BASE_URL|proxy)" "$CLAUDE_SETTINGS" 2>/dev/null; then
        BASE_URL_LINE=$(grep -E "ANTHROPIC_BASE_URL" "$CLAUDE_SETTINGS" | head -1 || echo "")
        if [[ -n "$BASE_URL_LINE" ]]; then
            if echo "$BASE_URL_LINE" | grep -qE "api\.anthropic\.com|bedrock|vertex"; then
                pass "settings.json 中 BASE_URL 指向官方"
            else
                fail "settings.json 中包含非官方 BASE_URL: $BASE_URL_LINE"
            fi
        fi
    else
        pass "settings.json 干净"
    fi

    # 版本检查
    if command -v claude &>/dev/null; then
        CLAUDE_VER=$(claude --version 2>/dev/null | head -1)
        info "Claude Code 版本: $CLAUDE_VER"
        # 提取版本号,建议升级到 2.1.197+
        VERSION_NUM=$(echo "$CLAUDE_VER" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
        if [[ -n "$VERSION_NUM" ]]; then
            REQUIRED="2.1.197"
            if [[ "$(printf '%s\n' "$REQUIRED" "$VERSION_NUM" | sort -V | head -n1)" == "$REQUIRED" ]]; then
                pass "版本 >= 2.1.197(客户端检测已回滚)"
            else
                warn "建议升级到 v2.1.197+  (npm install -g @anthropic-ai/claude-code@latest)"
            fi
        fi
    fi
else
    info "未安装 Claude Code 或 settings.json 不存在"
fi

# Device ID(仅提示,不建议随意清除)
if [[ -f "$HOME/.claude.json" ]]; then
    info "Device ID 文件存在: ~/.claude.json  (养号请勿手动清除)"
fi

# ============================================================================
# 7. 出口 IP 检查
# ============================================================================
section "7. 出口 IP 归属"

if command -v curl &>/dev/null; then
    IP_INFO=$(curl -s --max-time 8 ipinfo.io 2>/dev/null || echo "")
    if [[ -n "$IP_INFO" ]]; then
        IP=$(echo "$IP_INFO" | grep -oE '"ip":\s*"[^"]+"' | cut -d'"' -f4)
        COUNTRY=$(echo "$IP_INFO" | grep -oE '"country":\s*"[^"]+"' | cut -d'"' -f4)
        ORG=$(echo "$IP_INFO" | grep -oE '"org":\s*"[^"]+"' | cut -d'"' -f4)

        info "IP: $IP"
        info "国家: $COUNTRY"
        info "运营商: $ORG"

        if [[ "$COUNTRY" == "US" ]]; then
            pass "出口 IP 归属美国"
        elif [[ "$COUNTRY" == "CN" ]]; then
            fail "出口 IP 归属中国大陆  (需要代理到海外)"
        else
            warn "出口 IP 归属 $COUNTRY  (非美国,视工具而定可能受限)"
        fi

        # 检查 ORG 是否包含国内大厂关键词
        if echo "$ORG" | grep -qiE "alibaba|aliyun|tencent|qcloud|huawei|volces|bytedance|baidu"; then
            fail "运营商 hostname 包含中国大厂关键词!  这是最强风控信号"
        fi
    else
        warn "无法访问 ipinfo.io  (网络问题或代理未生效)"
    fi
fi

# ============================================================================
# 汇总
# ============================================================================
echo
echo -e "${BOLD}=================================${NC}"
echo -e "${BOLD}      诊断汇总${NC}"
echo -e "${BOLD}=================================${NC}"
echo -e "  ${GREEN}通过${NC}: $PASSED 项"
echo -e "  ${YELLOW}警告${NC}: $WARNINGS 项"
echo -e "  ${RED}问题${NC}: $ISSUES 项"
echo

if [[ $ISSUES -gt 0 ]]; then
    echo -e "${RED}${BOLD}⚠ 检测到 $ISSUES 个问题需要处理${NC}"
    echo -e "运行 ${BOLD}bash scripts/cleanup.sh${NC} 进行交互式清理"
    exit 1
elif [[ $WARNINGS -gt 0 ]]; then
    echo -e "${YELLOW}${BOLD}⚠ 有 $WARNINGS 个警告项,请人工判断${NC}"
    exit 0
else
    echo -e "${GREEN}${BOLD}✓ 所有检查项通过${NC}"
    exit 0
fi
