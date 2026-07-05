# AI 编码工具账号存活与反检测 Skill

> 一个可直接加载到 Claude Code / Codex / Cursor / Kimi Code / Trae 等主流 AI 编码工具的
> 结构化 Skill,涵盖检测机制拆解、四步防封 SOP、逐工具适配、可执行诊断脚本。

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Skill Version](https://img.shields.io/badge/version-1.2.0-blue.svg)]()
[![Last Updated](https://img.shields.io/badge/updated-2026--07--05-green.svg)]()

## 快速开始

### 一键诊断当前环境
```bash
git clone https://github.com/<你的用户名>/ai-coding-anti-ban.git
cd ai-coding-anti-ban
bash scripts/check.sh
```

输出示例:
```
== 1. 系统时区 ==
  ✓ Node.js 时区: Asia/Taipei  (安全)
== 3. 环境变量中的代理配置 ==
  ✗ ANTHROPIC_BASE_URL=https://xxx.aihubmix.com  (指向非官方端点,是主要检测触发条件!)
```

### 一键交互式清理
```bash
bash scripts/cleanup.sh
```

### 作为 Skill 加载

**Claude Code**:
```bash
mkdir -p ~/.claude/skills/
cp -r ai-coding-anti-ban ~/.claude/skills/
```

**Cursor / Codex / Kimi Code / Trae**:
把整个目录放到工具的 skills / prompts / instructions 目录下,或把 `SKILL.md` 内容
粘贴进对应的 system prompt / rules 文件。

## 目录结构

```
ai-coding-anti-ban/
├── SKILL.md                          # 主 skill 文件(含 YAML frontmatter)
├── README.md                         # 本文件
├── LICENSE                           # MIT
├── scripts/
│   ├── check.sh                      # 一键诊断
│   ├── cleanup.sh                    # 交互式清理
│   └── set-timezone-taipei.sh        # 时区一键切换
└── references/
    ├── detection-mechanism.md        # 检测机制技术详解
    ├── tool-specific-guide.md        # 逐工具适配指南
    └── registration-guide.md         # 海外账号注册与养号
```

## 核心内容一览

### 1. 检测机制全景

| 层级 | 检测项 | 命中信号 |
|-----|-------|---------|
| L1 时区 | Node.js `Intl.DateTimeFormat` | `Asia/Shanghai` / `Asia/Urumqi` |
| L2 域名黑名单 | 147 条中国大厂/AI Lab 域名 | 阿里、腾讯、字节、DeepSeek 等 |
| L3 关键词扫描 | 11 个 AI Lab 关键词 | `deepseek`, `moonshot`, `minimax`... |

**触发条件**:仅当设置了 `ANTHROPIC_BASE_URL` 指向非官方端点时激活。

### 2. 四步防封 SOP

1. **时区改为 `Asia/Taipei`**(避开检测名单)
2. **干净的美国 VPS + TUN 模式代理**(避开系统代理指纹)
3. **彻底清理代理与 BASE_URL 残留**(用本仓库 `cleanup.sh`)
4. **身份链清理**:美国手机号 + 美卡支付

### 3. 决策框架

| 你的画像 | 推荐路径 |
|---------|---------|
| 个人自用,追求最强能力 | Claude 官方 API + 四步 SOP |
| 团队/公司 | AWS Bedrock 或 Google Vertex AI |
| CI/CD 大批量 | Bedrock / Vertex API Key |
| 不想折腾 | Kimi Code / Trae / 通义灵码 |
| 数据不出境 | Cline + Ollama + Qwen2.5-Coder |

## 时效性说明

- **v2.1.197 (2026-07-01) 已回滚客户端检测代码**
- Anthropic 工程师 Thariq 公开承认这是"3 月的实验"
- 但历史封号数据不会撤销,服务端 `ANTI_DISTILLATION_CC` 策略依然可能生效
- Cursor / Codex 等工具有独立的地区检测,本 skill 依然有效

## 兼容性

| 工具 | 兼容度 | 备注 |
|-----|-------|-----|
| Claude Code | ✅ 完整支持 | 主要目标 |
| Codex CLI | ✅ 完整支持 | 需注意 OpenAI 独立地区检测 |
| Cursor | ✅ 部分适用 | IP 检测路径独立 |
| Kimi Code | ⚪ 无需伪装 | 官方支持大陆 |
| Trae | ⚪ 无需伪装 | 官方支持大陆 |
| Cline / Roo Code | ✅ 完全灵活 | 走用户自选 API |
| Windsurf | ✅ 部分适用 | 类似 Cursor 逻辑 |

## 证据与可信度

本 skill 中所有关键结论按证据强度分层标注:

- 🟢 **官方确认**:Anthropic/Cursor 官方文档或工程师公开承认
- 🟡 **逆向证据**:独立安全研究者反编译得到的代码级证据
- 🟠 **社区共识**:大量用户实测汇聚
- 🔴 **推测/存疑**:单一来源、未交叉验证

详见 `SKILL.md` 第 6 节。

## 免责声明

- 本 skill 描述的伪装/绕过操作**可能违反 Anthropic / OpenAI / Cursor 等服务条款**
- 使用可能导致账号封禁与付费损失,决定前请自行权衡
- 官方合规路径始终是首选:Claude 官方 API、AWS Bedrock、Google Vertex AI
- 本文档基于公开报道整理,不代表作者鼓励规避服务条款

## 参考来源

- [@app_sail 原始防封指南](https://x.com/app_sail/status/2072494971643715658)(一线经验)
- [Tech Times: Claude Code Hid Proxy Fingerprints](https://www.techtimes.com/articles/319415/20260701/claude-code-hid-proxy-fingerprints-system-prompts-anthropic-promises-fix.htm)
- [VendorDeep: The Claude Code Monitoring Gate](https://vendordeep.com/analysis/the-claude-code-monitoring-gate-from-unicode-steganography-to-ai-supply-chain-trust-crisis.html)
- [Cursor 官方 Regions 说明](https://cursor.com/help/security-and-privacy/regions.md)

## 贡献

发现新的检测机制、工具变化、或有更好的清理方案?欢迎 PR。

## License

MIT — 详见 [LICENSE](LICENSE)。
