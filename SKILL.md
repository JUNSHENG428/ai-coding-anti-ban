---
name: ai-coding-anti-ban
description: |
  AI 编码工具(Claude Code / Codex / Cursor / Kimi Code / Trae 等)在中国大陆使用的
  账号存活与反检测完整方案。加载此 skill 当用户询问 AI 编码工具封号、地区限制、
  代理配置、时区检测、ANTHROPIC_BASE_URL、账号安全、注册养号,或提到具体工具
  被封禁、无法使用、region not supported 等场景。涵盖:检测机制原理拆解、
  四步 SOP 防封方案、逐工具适配指南、可执行的诊断与清理脚本、按用户画像分流的
  决策框架。所有检测细节均附证据来源与可信度标注。
version: 1.2.0
author: majunsheng (based on @app_sail's guide + independent reverse-engineering evidence)
last_updated: 2026-07-05
license: MIT
tags: [claude-code, cursor, codex, kimi-code, trae, anti-ban, china, proxy, ai-coding]
compatible_tools:
  - claude-code
  - codex
  - cursor
  - kimi-code
  - trae
  - windsurf
  - cline
  - roo-code
---

# AI 编码工具账号存活与反检测完整方案

> **重要时效性提示** (2026-07-05):
> Anthropic 工程师 Thariq 已公开承认 Claude Code v2.1.91 – v2.1.196 存在实验性检测代码,
> **v2.1.197 (2026-07-01 发布) 已回滚该机制**([techtimes.com](https://www.techtimes.com/articles/319415/20260701/claude-code-hid-proxy-fingerprints-system-prompts-anthropic-promises-fix.htm))。
> 但:①历史封号数据不会撤销;②Anthropic 服务器端 ANTI_DISTILLATION_CC 特性依然存在;
> ③Cursor / Codex 等其他工具有独立的地区检测路径。本 skill 依然有效。

---

## 0. 何时使用此 Skill

**触发场景**(命中任一即加载):
- 用户报告 Claude Code / Cursor / Codex / Kimi Code / Trae 账号被封
- 询问"claude code 防封""cursor 地区限制""region not supported"
- 讨论 `ANTHROPIC_BASE_URL`、中转站、代理配置
- 询问如何注册海外 AI 编码工具账号
- 询问时区/IP/手机号/支付卡对账号安全的影响
- 提到"养号""伪装""美国 VPS""美区 Apple Pay"等关键词

---

## 1. 检测机制全景 — 为什么被封

### 1.1 Claude Code 的三层客户端检测(已公开确认)

**触发条件**:只有当用户设置了环境变量 `ANTHROPIC_BASE_URL` 指向非 `api.anthropic.com` 的端点时,检测才会激活。
官方 API 直连的用户不受此检测影响。([techtimes.com](https://www.techtimes.com/articles/319415/20260701/claude-code-hid-proxy-fingerprints-system-prompts-anthropic-promises-fix.htm))

| 层级 | 检测内容 | 命中信号 |
|-----|---------|---------|
| L1 时区 | 读系统时区 | `Asia/Shanghai` 或 `Asia/Urumqi` |
| L2 域名黑名单 | 代理 hostname 比对 147 条名单 | 百度、阿里、蚂蚁、字节、DeepSeek、Moonshot、MiniMax、StepFun、Zhipu、Baichuan、DashScope 等 |
| L3 关键词扫描 | hostname 里的 11 个 AI Lab 关键词 | `deepseek`, `moonshot`, `minimax`, `zhipu`, `baichuan`, `stepfun`, `dashscope` 等 |

### 1.2 结果的隐蔽信道回传(Steganography)

命中后**不发独立网络请求**,而是把结果编码进每次请求的 system prompt 里两个人眼不可见的细节:

- **日期分隔符**:命中中国时区 → `2026-06-30` 变成 `2026/06/30`
- **撇号 Unicode 码点切换**(在 `Today's date is` 里):
  - `'` (ASCII U+0027) — 无命中
  - `'` (U+2019 Right Single Quotation Mark) — 代理匹配中国域名
  - `ʼ` (U+02BC Modifier Letter Apostrophe) — 代理匹配 AI Lab 关键词
  - `ʹ` (U+02B9 Modifier Letter Prime) — 两者都命中

服务器一 parse 就知道你的完整画像。**账号不会立即封,而是进风控队列累积打分**,到阈值触发。
这解释了为什么有人几个月才被封、有人几天就没了。

### 1.3 服务器端 ANTI_DISTILLATION_CC(未回滚)

2026-03-31 泄露的 51 万行 Claude Code 源码里发现了 `ANTI_DISTILLATION_CC` feature flag。
该机制**独立于客户端检测**,在服务端对可疑用户主动注入噪声数据,降低蒸馏质量。
即使客户端检测回滚,此服务端策略依然可能生效。([vendordeep.com](https://vendordeep.com/analysis/the-claude-code-monitoring-gate-from-unicode-steganography-to-ai-supply-chain-trust-crisis.html))

### 1.4 其他工具的独立检测路径

| 工具 | 检测方式 | 对应策略 |
|-----|---------|---------|
| **Cursor** | IP 地理 + 账号地区标记 | 美国 IP + 独立域名邮箱注册 ([cursor.com/help/regions](https://cursor.com/help/security-and-privacy/regions.md)) |
| **Codex (OpenAI)** | OpenAI 账号地区 + IP + 支付卡 BIN | 美国 IP + 美卡 + 美国手机号 |
| **Kimi Code (Moonshot)** | 官方支持大陆,无需伪装 | 直接使用 |
| **Trae (字节)** | 官方支持大陆 | 直接使用 |
| **Windsurf / Codeium** | IP + 账号地区 | 美国 IP + 干净邮箱 |
| **Cline / Roo Code** | 走用户自己的 API Key,无独立检测 | 取决于所用 API 提供商 |

### 1.5 真正的封号第一原因:账号共享

基于泄露源码分析,Claude Code 还有 Device ID 永久标识(存于 `~/.claude.json`)+ 40+ 维环境指纹 +
640+ 种遥测事件,分三路并发上报(Anthropic API、Datadog、GrowthBook)。
**同一 Account UUID 出现在多个 Device ID / IP 上是最强封号信号**,拼车党最容易团灭。

---

## 2. 防封 SOP — 四步走

### Step 1: 时区改为 `Asia/Taipei`

**为什么是台北而非新加坡**:
- 新加坡是二手号商聚集地,是下一个可能被加入检测名单的候选
- 台北在 Claude/OpenAI 官方支持区域内,是合法服务时区
- 显示时间与北京相同(都是 UTC+8),日历日程正常

**macOS**:
```
系统设置 → 通用 → 日期与时间
  → 关闭「自动设置时区」
  → 手动搜索 Taipei / 台北
系统设置 → 隐私与安全性 → 定位服务 → 系统服务
  → 关闭「设定时区」  ← 关键!否则 Wi-Fi 定位会把时区拉回上海
```

**iPhone**(必须同步改,防止 iCloud 偏好同步):
```
设置 → 通用 → 日期与时间 → 关闭自动设置 → 选台北
设置 → 隐私与安全性 → 定位服务 → 系统服务 → 关闭设定时区
```

**Windows**:
```
设置 → 时间和语言 → 日期和时间
  → 关闭「自动设置时区」
  → 时区选 (UTC+08:00) Taipei
```

**Linux**:
```bash
sudo timedatectl set-timezone Asia/Taipei
```

**验证**(所有平台):
```bash
node -e "console.log(Intl.DateTimeFormat().resolvedOptions().timeZone)"
# 期望输出: Asia/Taipei
```
这个 API 正是 Claude Code 内部读时区用的。

### Step 2: 干净的美国出口 + TUN 模式代理

**VPS 选型原则**:
- ✅ **首选独立域名主机商**:Hostinger、CloudCone、Vultr、Linode、DigitalOcean
- ✅ **可用大厂云但仅限美国区**:AWS / GCP / Azure 的美国区域
- ❌ **绝对避开**:任何名字带 `alibaba` / `aliyun` / `tencent` / `qcloud` / `huawei` / `volces` / `bytedance` 的服务商,**即使标注「海外版/国际版」**

**为什么**:即使 IP 归属地在美国,只要 hostname 反查出中国大厂域名(如 `*.aliyun.com`),
"美国出口 + 阿里云域名" 这个组合的风控分**可能比直接从大陆访问还高**。

**代理必须用 TUN 模式,而非系统代理**:
- ❌ 系统代理模式:客户端把 macOS 网络偏好里的 HTTP/HTTPS proxy 改成 `127.0.0.1:7890`,`scutil --proxy` 一查就有,被一眼看穿
- ✅ TUN 模式:客户端在内核层创建虚拟网卡(utun0),劫持全系统 IP 流量,`scutil --proxy` 全 0,客户端感知不到代理存在

**配置后验证**:
```bash
# 系统代理应全 0
scutil --proxy | grep -E "HTTPEnable|HTTPSEnable"

# 出口 IP 应为美国
curl -s ipinfo.io | grep -E '"ip"|"country"|"org"'
```

### Step 3: 彻底清理代理与 BASE_URL 残留

**这是最容易翻车的一步**。TUN 模式只解决"macOS 网络层看不到代理",但环境变量、shell 配置、
工具链配置里的残留是独立问题,必须单独清理。

**重点清理项**(用 `scripts/check.sh` 一键扫描):
- `~/.zshrc` / `~/.bashrc` / `~/.profile` / `~/.zshenv` 中的 `HTTP_PROXY` / `HTTPS_PROXY`
- `~/.npmrc` 中的 `proxy` / `https-proxy`
- `git config --global` 中的 `http.proxy` / `https.proxy`
- `~/.claude/settings.json` 中的 `env.ANTHROPIC_BASE_URL`
- 当前 shell 的 `env | grep -iE "anthropic|claude|proxy"`
- Homebrew 的代理配置

**最容易被漏掉的**:`ANTHROPIC_BASE_URL`。用过第三方中转站(aihubmix、openai-sb、
各种镜像站)或 Claude Code Router,很可能留下了指向非 anthropic.com 的 base URL,
服务端一收请求看 Host 头就知道你在走中转。

### Step 4: 身份链清理(手机号 + 支付)

**手机号**:
- 国内号 = 立即拉黑
- 临时接码平台号 = 注册能过但会被后续风控标记
- ✅ **推荐**:美国实体卡如 RedPocket(AT&T 网络)、Ultra Mobile、Tello
- 关键属性:**固定归属地、可长期收短信**

**支付卡**:
- 国内双币卡 / 虚拟卡 = 要么付不了要么易被封控
- ✅ **推荐美卡选项**:
  - Mercury Bank(适合有美国公司的开发者)
  - Capital One(入门,需先办 ITIN)
  - HSBC US 汇丰卓越(接受国内客户跨境办理)
- ✅ **绑定路径**:美卡 → 美区 Apple Pay 或 美区 PayPal → Claude / OpenAI 订阅

---

## 3. 决策框架 — 按用户画像分流

在给用户建议前,先判断他的画像:

| 画像 | 推荐路径 | 原因 |
|-----|---------|-----|
| **个人单机自用** | 本 skill 完整四步 SOP | 成本可控,切断本地信号 |
| **多人团队** | 一人一号,禁止共享 Cookie/Session | 共享账号是第一封号原因 |
| **CI/CD 大批量调用** | AWS Bedrock / Google Vertex AI 的 Claude | 走 API Key,自动禁用遥测,规避直连风控 |
| **求彻底稳定** | 官方 API + 合规美国 IP | 完全与客户端指纹解耦 |
| **只是想用 AI 编码** | Kimi Code / Trae / 通义灵码 | 官方支持大陆,无需折腾 |
| **纯本地部署** | Cline/Roo Code + Ollama / LM Studio + Qwen/DeepSeek | 完全规避区域限制 |

---

## 4. 逐工具适配

见 [`references/tool-specific-guide.md`](references/tool-specific-guide.md) 详细说明各工具的:
- 是否受本 skill 描述的检测影响
- 需要特别注意的配置项
- 替代方案推荐

---

## 5. 可执行工具

### 一键诊断
```bash
bash scripts/check.sh
```
扫描时区、代理、环境变量、各工具配置文件,输出彩色报告。

### 一键清理(交互式,不会盲改配置)
```bash
bash scripts/cleanup.sh
```
逐项询问是否清理检测到的残留。

### 时区快速切换(macOS)
```bash
bash scripts/set-timezone-taipei.sh
```

---

## 6. 可信度标注

本 skill 中的信息按证据强度分层:

| 标记 | 含义 |
|-----|-----|
| 🟢 **官方确认** | Anthropic/Cursor 官方文档或工程师公开承认 |
| 🟡 **逆向证据** | 独立安全研究者反编译二进制得到的代码级证据 |
| 🟠 **社区共识** | 大量用户实测汇聚的经验规律 |
| 🔴 **推测/存疑** | 单一来源、未交叉验证的说法 |

**关键结论标注**:
- 🟢 v2.1.91 – v2.1.196 存在检测代码,v2.1.197 回滚 —— Anthropic 工程师 Thariq 公开确认
- 🟢 只有 `ANTHROPIC_BASE_URL` 非官方时才触发 —— Tech Times 独立分析
- 🟡 147 条域名黑名单具体内容 —— Adnane Khan 逆向报告
- 🟡 三种 Unicode 撇号分层编码 —— LegitMichel777 Reddit 逆向报告
- 🟠 拼车/共享账号是第一封号原因 —— 社区大量案例汇总
- 🔴 三种撇号对应的"用户类型分层"具体语义 —— 部分推测

---

## 7. 免责声明

- 本 skill 描述的伪装/绕过操作**可能违反 Anthropic / OpenAI / Cursor 等服务条款**
- 使用可能导致账号封禁与付费损失,决定前请自行权衡
- 官方合规路径始终是首选:Claude 官方 API、AWS Bedrock、Google Vertex AI
- 本文档基于公开报道整理,不代表作者鼓励规避服务条款
- Anthropic 已回滚检测代码,后续策略可能变化,请关注官方公告

---

## 8. 参考资料

- [Tech Times: Claude Code Hid Proxy Fingerprints in System Prompts](https://www.techtimes.com/articles/319415/20260701/claude-code-hid-proxy-fingerprints-system-prompts-anthropic-promises-fix.htm)
- [VendorDeep: The Claude Code Monitoring Gate](https://vendordeep.com/analysis/the-claude-code-monitoring-gate-from-unicode-steganography-to-ai-supply-chain-trust-crisis.html)
- [Let's Data Science: Anthropic Tightens Controls Over Model Access](https://letsdatascience.com/news/anthropic-tightens-controls-over-model-access-25bf38bc)
- [Cursor 官方 Regions 说明](https://cursor.com/help/security-and-privacy/regions.md)
- [BlockTempo: Claude Code 塞入间谍暗码报道](https://www.blocktempo.com/claude-code-steganography-china-users-thariq-anthropic-reseller-distillation-rollback/)
- 原始一线经验:[@app_sail on X](https://x.com/app_sail/status/2072494971643715658)
