# 逐工具适配指南

针对 SKILL.md 中列出的每个 AI 编码工具,给出具体的配置建议、注意事项、替代方案。

---

## Claude Code (Anthropic)

### 现状(2026-07 之后)
v2.1.197 已回滚客户端检测,但:
- 历史封号记录不会撤销
- 服务端 ANTI_DISTILLATION_CC 依然存在
- Anthropic 依然会用其他信号(共享账号、IP、支付)封号

### 推荐配置

**方案 A:官方 API 直连(最稳)**
```bash
# 不要设置 ANTHROPIC_BASE_URL
unset ANTHROPIC_BASE_URL
# 用美国 IP + 官方 API Key
export ANTHROPIC_API_KEY="sk-ant-..."
claude
```

**方案 B:AWS Bedrock(企业首选)**
```bash
export CLAUDE_CODE_USE_BEDROCK=1
export AWS_REGION=us-east-1
export AWS_PROFILE=your-profile
# 自动禁用遥测,与客户端指纹解耦
claude
```

**方案 C:Google Vertex AI**
```bash
export CLAUDE_CODE_USE_VERTEX=1
export CLOUD_ML_REGION=us-east5
export ANTHROPIC_VERTEX_PROJECT_ID=your-project
claude
```

**方案 D:必须走中转站**(承担风险)
- 时区 = Asia/Taipei
- TUN 模式代理到干净美国 VPS
- 清理所有历史 proxy 残留
- **升级到 v2.1.197 或更高版本**(客户端检测已移除)

### 配置文件位置
- `~/.claude/settings.json`(注意 `env.ANTHROPIC_BASE_URL`)
- `~/.claude.json`(Device ID 存储,养号请勿手动清空)

---

## Cursor

### 现状
Cursor 明确对中国大陆做 IP 地理限制,官方文档承认部分模型不对某些地区开放。

### 推荐配置

**注册阶段**:
1. 美国 IP(住宅 IP 最佳,数据中心 IP 也可)
2. 独立域名邮箱(2925 邮箱已失效,推荐自建域名邮箱如 `you@yourdomain.com`)
3. **不要用国内手机号**验证

**日常使用**:
- Settings → AI → Proxy:填写代理地址(如果 TUN 模式没覆盖 Electron 进程)
- Settings → Network → HTTP/1.0(社区传言可绕,但官方不断修补)
- 优先用 Auto 模式,让 Cursor 自动选可用模型

**如果卡在 "This model provider doesn't serve your region"**:
1. 切换到其他可用模型(GPT / Gemini)
2. 或接入自己的 API Key(Settings → Models → Add Custom Key)
3. 或降级到本地模型(Ollama + Qwen2.5-Coder / DeepSeek-Coder)

### 替代方案
- Windsurf(Codeium):功能类似,地区限制稍宽松
- Continue.dev:纯 VSCode 插件,自带 API Key 可完全绕过

---

## Codex (OpenAI CLI)

### 现状
OpenAI 对大陆封锁比 Anthropic 更早、更彻底。

### 推荐配置
- 需要在美国注册的 OpenAI 账号(不能是国内号迁移)
- 美国 IP(数据中心 IP 大部分被 OpenAI 封,住宅 IP 更稳)
- 美国手机号验证(SMS-Activate 等临时号成功率低)
- 美卡支付(国内双币卡已全面被拒)

### 替代方案
- **官方 API + LiteLLM Proxy**:自己搭代理层,降低直接 CLI 检测
- **Azure OpenAI**:企业渠道,合规但需要审批
- **国内替代**:通义千问 Qwen / DeepSeek 官方 CLI

---

## Kimi Code (Moonshot AI)

### 现状
Moonshot 是国内公司,Kimi Code 官方支持大陆,**无需任何伪装**。

### 推荐配置
```bash
# 直接注册使用,无地区限制
kimi-code
```

### 优缺点
- ✅ 无地区限制、支付方便、中文支持好
- ❌ Agent 复杂任务能力相对 Claude 有差距
- ❌ 代码生成质量略低于 Claude Sonnet 4/GPT-5

---

## Trae (字节跳动)

### 现状
字节国产 AI IDE,官方支持大陆,类似 Cursor 的产品形态。

### 推荐配置
- 直接注册使用
- 支持接入 DeepSeek / 豆包 / GPT / Claude(需自带 Key)
- 免费额度较慷慨

### 适合场景
- 想要 Cursor 类似体验但不想折腾伪装
- 团队协作(字节生态整合好)
- 中文注释、中文对话为主的项目

---

## Windsurf (Codeium)

### 现状
比 Cursor 地区限制稍宽松,但部分模型仍受限。

### 推荐配置
- 美国 IP 注册
- 免费版可用大部分基础模型
- Pro 版需要美卡支付

---

## Cline / Roo Code / Continue.dev (VSCode 插件)

### 现状
这些插件**本身不做地区检测**,完全依赖用户配置的 API 提供商。

### 推荐配置(最灵活)

**方案 1:自带 Claude/GPT API Key**
- 用官方 API Key 直连(如果 IP 允许)
- 或走 OpenRouter / LiteLLM 中转

**方案 2:本地模型(完全离线)**
```bash
# 安装 Ollama
brew install ollama
ollama pull qwen2.5-coder:14b
ollama pull deepseek-coder-v2:16b

# 在 Cline 中配置
# Provider: Ollama
# Base URL: http://localhost:11434
# Model: qwen2.5-coder:14b
```

**方案 3:混合(推荐)**
- 简单任务用本地 Qwen/DeepSeek
- 复杂任务切到 Claude/GPT API

### 优点
- 完全规避区域检测
- 数据不出本地(合规友好)
- 灵活切换模型

### 缺点
- 本地模型能力有上限(14B-32B 模型对复杂 agent 任务力不从心)
- 需要一定硬件(建议 32GB+ 内存 + Apple Silicon 或 GPU)

---

## 通义灵码 / 智谱 CodeGeeX / 百度 Comate

国内三大厂的 AI 编码工具,**都对大陆完全开放**,免费额度充足。

适合:
- 完全不想折腾伪装的用户
- 企业合规要求高(数据不出境)
- 中文场景为主

不适合:
- 需要顶尖 agent 能力的用户(与 Claude Code 差距明显)
- 需要英文技术栈深度理解的场景

---

## 一句话选型指南

| 你的情况 | 首选 |
|---------|-----|
| 会折腾,追求最强能力 | Claude Code(官方 API)+ 本 skill 四步 SOP |
| 团队/公司使用 | AWS Bedrock 或 Google Vertex 上的 Claude |
| 不想折腾,能力够用即可 | Kimi Code / Trae |
| 隐私优先,数据不出本地 | Cline + Ollama + Qwen2.5-Coder |
| 已经在用 Cursor,不想换 | 美国 IP + 独立域名邮箱重新注册 |
| CI/CD 大批量调用 | Bedrock / Vertex Claude API |
