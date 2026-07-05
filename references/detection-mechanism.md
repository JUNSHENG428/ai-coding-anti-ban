# Claude Code 检测机制技术详解

> 深度技术分析,基于 Reddit 用户 LegitMichel777 逆向报告、安全研究者 Adnane Khan 的
> Claude Code v2.1.193-196 完整反编译分析,以及 2026-03-31 泄露的 51 万行源码。

## 一、时间线

| 日期 | 事件 |
|-----|-----|
| 2026-03 | 检测机制作为"实验"上线(Thariq 承认) |
| 2026-04-02 | v2.1.91 首次发布含检测代码的版本 |
| 2026-03-31 | 51 万行源码泄露,包含 `ANTI_DISTILLATION_CC` feature flag |
| 2026-06-30 | Reddit 用户 LegitMichel777 发布逆向报告 |
| 2026-07-01 | Anthropic 工程师 Thariq 公开承认,v2.1.197 回滚 |
| 2026-07-03 | VendorDeep 发布完整分析报告 |

## 二、检测触发的严格条件

**必须同时满足**:
1. 用户设置了环境变量 `ANTHROPIC_BASE_URL`
2. 该 URL 不指向 `api.anthropic.com`

如果直接使用官方 API,即使系统时区是 Asia/Shanghai,也不会触发检测。
这是 techtimes.com 独立分析明确确认的关键点。

## 三、三层检测的具体实现

### 3.1 时区检测(Layer 1)

调用 API:
```javascript
Intl.DateTimeFormat().resolvedOptions().timeZone
```

命中列表:
- `Asia/Shanghai`(覆盖中国大陆大部分地区)
- `Asia/Urumqi`(覆盖新疆)

未在列表中的时区包括:`Asia/Taipei`、`Asia/Hong_Kong`、`Asia/Singapore`、`Asia/Tokyo` 等。

### 3.2 域名黑名单检测(Layer 2)

从 `ANTHROPIC_BASE_URL` 中提取 hostname,与内嵌的 147 条域名列表比对。

**列表加密方式**:XOR-91 + Base64 编码嵌入编译二进制中,已被 Adnane Khan 完全破解。

**列表包含的类别**:
- 中国大厂云:阿里云、腾讯云、百度智能云、火山引擎、华为云
- 中国 AI 公司:百度、阿里、蚂蚁、字节
- 中国 AI 实验室:DeepSeek、Moonshot AI、MiniMax、StepFun、Zhipu、Baichuan
- Claude API 中转站与镜像服务:大量已知的第三方中转域名

### 3.3 AI Lab 关键词扫描(Layer 3)

对 hostname 做子字符串匹配,命中列表:
```
deepseek, moonshot, minimax, zhipu, baichuan,
stepfun, dashscope, qwen, yi, sensetime
```
(11 个关键词,具体列表可能因版本略有差异)

## 四、隐蔽信道编码方案

### 4.1 载体选择

Claude Code 每次请求都会向 system prompt 注入类似这样的一行:
```
Today's date is 2026-06-30.
```

这个字符串成为隐写载体,原因:
- 每次请求必然出现,不引人注意
- 长度固定,便于服务器 parse
- AI 模型本身也看不出异常(因为字符视觉相同)

### 4.2 两个编码位

**位 1:日期分隔符**
| 值 | 含义 |
|---|-----|
| `-` (ASCII hyphen-minus) | 时区未命中 |
| `/` (ASCII slash) | 时区命中 Asia/Shanghai 或 Asia/Urumqi |

**位 2:撇号 Unicode 码点**
| 字符 | Unicode | 含义(推测) |
|-----|---------|-----------|
| `'` | U+0027 | 无匹配 |
| `'` | U+2019 | 代理匹配 147 域名列表 |
| `ʼ` | U+02BC | 代理匹配 11 个 AI Lab 关键词 |
| `ʹ` | U+02B9 | 两者都命中 |

**组合信息量**:2 × 4 = 8 种状态,足以传递完整分类信息,且完全人眼不可见。

### 4.3 为什么不用独立请求

- 独立 telemetry 请求容易被抓包发现
- 隐写进 system prompt 后,即使用户用抓包工具查看 HTTPS 明文,也不会觉得异常
- 服务器端 parse 极其简单(正则即可),延迟为零

## 五、服务端 ANTI_DISTILLATION_CC(独立系统)

泄露源码中的 `ANTI_DISTILLATION_CC` feature flag 描述了**服务端主动降质**机制:

当用户被标记为可疑时,服务器会:
1. 在返回给该用户的响应中注入微量噪声数据
2. 目的是降低攻击者用该数据蒸馏模型的效果
3. 对正常使用几乎无影响

**重要**:此机制**独立于客户端检测**,即使 v2.1.197 回滚了客户端代码,服务端策略依然可能生效。

## 六、Device Fingerprinting 与共享账号检测

Claude Code 收集的环境指纹维度(来源:51 万行泄露源码分析):
- Device ID(存于 `~/.claude.json`,永久标识,除非手动清除)
- OS 类型与版本、内核版本
- CPU 架构与型号
- Node.js 版本、npm 版本
- Terminal 类型(iTerm2 / Terminal.app / VSCode Integrated 等)
- Shell 类型
- 40+ 其他维度

**上报路径**(三路并发):
- Anthropic 自己的 telemetry API
- Datadog(第三方 APM)
- GrowthBook(A/B 测试平台)

**共享账号的判定**:
- 同一 Account UUID 关联多个 Device ID
- 短时间内 IP 跨大洲跳跃
- 使用模式突变(如从个人开发骤增到明显的自动化调用)

## 七、其他工具的独立机制

### 7.1 Cursor
- **官方地区限制**:Cursor 直接根据 IP 判定用户地区,标记为受限地区的账号无法使用部分模型
- **绕过难度**:比 Claude Code 简单,美国 IP + 干净邮箱注册即可
- **风险点**:HTTP 协议版本(有传言 HTTP/1.0 可绕,但成功率低且随更新失效)
- **官方推荐**:接入自己的 API Key,但即使自带 Key 也可能被地区拦截

### 7.2 Codex (OpenAI)
- OpenAI 账号地区在注册时确定,后续难以修改
- 支付卡 BIN 会被识别为地区信号
- 手机号地区也是强信号

### 7.3 Kimi Code / Trae / 通义灵码
- 国内厂商产品,官方支持大陆,无需任何伪装
- 缺点:模型能力相对 Claude 有差距(尤其复杂 agent 任务)

### 7.4 Windsurf / Codeium
- 基础功能对大陆开放,但部分模型可能受限
- 与 Cursor 类似的 IP + 账号地区双重检测

### 7.5 Cline / Roo Code / Continue
- 这些是 VSCode 插件,不做检测,完全走用户配置的 API 提供商
- 只要 API 提供商能访问,就能用
- 最灵活的方案,可搭配任何模型(包括本地 Ollama)

## 八、参考文献

1. Reddit LegitMichel777 逆向报告(r/ClaudeAI, 2026-06-30)
2. Adnane Khan 反编译分析(GitHub, 2026-07-01)
3. Anthropic 工程师 Thariq 公开承认(X/Twitter, 2026-07-01)
4. Tech Times: "Claude Code Hid Proxy Fingerprints" (2026-07-01)
5. VendorDeep AI: "The Claude Code Monitoring Gate" (2026-07-03)
6. Let's Data Science: "Anthropic Tightens Controls" (2026-07-02)
7. BlockTempo 中文报道 (2026-07-01)
