# Claude Code 国产模型一键配置（claude-code-cn-setup）

[![license](https://img.shields.io/badge/license-MIT-green.svg)](./LICENSE)
[![platform](https://img.shields.io/badge/platform-Windows%20%7C%20PowerShell%205.1%2B-blue.svg)](#)
[![dependencies](https://img.shields.io/badge/dependencies-none-brightgreen.svg)](#)

把**官方 Claude Code（CLI）**接到国内官方提供的 Anthropic 兼容端点（DeepSeek / 智谱 GLM / Kimi / MiniMax / 阿里云百炼通义千问 / 火山方舟 Coding Plan / 自定义）。
关键词：Claude Code 配置、DeepSeek Anthropic 接口、Kimi K3、GLM、Qwen、MiniMax、Windows 一键脚本、settings.json、环境变量、免登录。

双击运行 → 选厂商 → 粘贴 API Key → 自动测连通性 → 自动写配置（先备份、可一键恢复）。不装任何第三方软件，不改系统设置，只改 Claude Code 自己的两个配置文件。

> 说明：这是国产模型，不是 Anthropic 官方 Claude 模型；本工具与 Anthropic 无关。

## 快速开始

1. 先装好官方 Claude Code（装好才有 `claude` 命令）：
   `npm install -g @anthropic-ai/claude-code`（国内可先 `npm config set registry https://registry.npmmirror.com`）
2. 到任一家厂商控制台申请 API Key，并确认模型名
3. 双击 `run.bat`（或在 PowerShell 里运行 `setup.ps1`）
4. 按向导：选编号 → 回车用默认端点 → 模型名（回车用默认）→ 粘贴 Key → 看连通性测试 → 写入
5. 重开终端，运行 `claude`，输入 `/status` 确认生效

## 运行效果（示例）

```text
== 配置：DeepSeek ==
  Base URL : https://api.deepseek.com/anthropic
  模型     : deepseek-flash
  API Key  : sk-2****e1be

== 连通性测试 ==
  连通成功 ✔  ({"id":"…","type":"message","role":"assistant","model":"deepseek-flash","content":[…)

== 写入配置 ==
  ✔ C:\Users\<你的用户名>\.claude\settings.json
    （原文件已备份：settings.json.bak-20261231-093840）
  ✔ C:\Users\<你的用户名>\.claude.json（hasCompletedOnboarding = true）

== 完成 ==
下一步：重开一个终端运行  claude  ，进去后输入 /status 能看到 ANTHROPIC_BASE_URL 就是你刚配的地址。
```

## 预设厂商（截至 2026-12-30，以官方文档为准）

| 厂商 | Base URL | 示例模型（可改） | 文档 |
|---|---|---|---|
| DeepSeek | `https://api.deepseek.com/anthropic` | `deepseek-flash`、`deepseek-v4-pro[1m]` | https://api-docs.deepseek.com/zh-cn/quick_start/agent_integrations/claude_code |
| 智谱 GLM | `https://open.bigmodel.cn/api/anthropic`（国际 `https://api.z.ai/api/anthropic`） | `glm-5.x`（可带 `[1m]`） | https://docs.bigmodel.cn/cn/guide/coding/claude_code |
| Kimi（月之暗面） | `https://api.moonshot.cn/anthropic`（Coding Plan `https://api.kimi.com/coding/`） | `kimi-k3` 等 | https://platform.moonshot.cn/docs |
| MiniMax | `https://api.minimaxi.com/anthropic` | `MiniMax-M3.1-Flash[1m]` 等 | https://platform.minimaxi.com/docs |
| 阿里云百炼（通义千问） | 按量 `https://dashscope.aliyuncs.com/apps/anthropic`；Coding Plan `https://coding.dashscope.aliyuncs.com/apps/anthropic` | `qwen3.7-max` 等 | https://help.aliyun.cn/zh/model-studio/claude-code |
| 火山方舟 Coding Plan | `https://ark.cn-beijing.volces.com/api/coding`（不要用 `/api/v3`） | `ark-code-latest`（控制台切换模型） | https://docs.volcengine.com/docs/82379/1928261 |
| 自定义 | 你的 Anthropic 兼容端点（不要带 `/v1`） | 端点支持的模型 | — |

模型名和端点会随厂商更新——上面只是默认建议，**以控制台/官方文档为准**；连通性测试会帮你发现问题（400 多半是模型名不对；**返回网页 HTML 也算失败**，说明 Base URL 填成了控制台/官网网页而不是 API 端点）。

## 它改了什么

- `%USERPROFILE%\.claude\settings.json` 的 `env` 块：
  - `ANTHROPIC_BASE_URL`、`ANTHROPIC_AUTH_TOKEN`、`ANTHROPIC_MODEL`
  - `ANTHROPIC_DEFAULT_OPUS_MODEL` / `SONNET` / `HAIKU`、对应的 `*_MODEL_NAME`、`CLAUDE_CODE_SUBAGENT_MODEL`
  - `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1`
  - 移除会冲突的 `ANTHROPIC_API_KEY`；**其他键（theme、mcpServers 等）原样保留**
- `%USERPROFILE%\.claude.json` 的 `hasCompletedOnboarding: true`（跳过官方登录引导，其余内容保留）
- 每次修改前自动备份为 `settings.json.bak-时间戳` / `.claude.json.bak-时间戳`
- 写入为 **UTF-8 无 BOM**；如果原文件不是合法 JSON，会中止且不做任何修改
- 写入前校验：Base URL 必须 `https://`、不能以 `/v1` 结尾、不能带 `?` / `#` 之类的网页参数、不能是 `/console` 这类控制台路径；模型名不能带空格
- 连通性测试**不只看 HTTP 200**：要求返回体是 Anthropic 兼容的 JSON（含 `content` / `type: message` 等字段）；返回 HTML 网页（控制台网页被 POST 也会回 200）、返回 `error`、返回非 JSON 一律判失败，不会写入
- `-Provider restore` 按备份文件的写入时间选**最近一份**（`settings.json.bak-*` 与 `.claude.json.bak-*`），不按文件名排序

## 命令行

```powershell
# 交互向导
powershell -NoProfile -ExecutionPolicy Bypass -File .\setup.ps1
# 非交互
powershell -NoProfile -ExecutionPolicy Bypass -File .\setup.ps1 -Provider deepseek -ApiKey sk-xxx -Model deepseek-flash
powershell ... -Provider list                        # 列出预设
powershell ... -Provider show                        # 查看当前配置（Key 打码）
powershell ... -Provider restore                     # 用最近一次备份恢复
```

开关：`-TestOnly`（只测连通性不写入）、`-DryRun`（只预览不写入）、`-NoTest`（不测直接写）、`-Yes`（测试失败也强制写入）、`-ConfigDir <dir>` / `-ClaudeJson <file>`（换配置文件位置，测试用）。

退出码：0 成功；1 测试失败或写失败；2 参数错误。

## 常见问题

| 现象 | 原因 / 处理 |
|---|---|
| `API Error: API returned an empty or malformed response (HTTP 200) … body is an HTML page … server nginx` | Base URL 填成了控制台/官网的**网页地址**（例如 `https://platform.moonshot.cn/console...`）。用 `-Provider show` 看 `ANTHROPIC_BASE_URL`，重跑向导改填官方文档里的 API 端点（如 `https://api.moonshot.cn/anthropic`），或 `-Provider restore` 退回上一份配置 |
| 脚本输出 `HTTP 200 但返回的是网页（HTML），不是 API 响应` | 同上：地址不是 API 端点。测试会拒绝这种"假 200"，不会写入 |
| 模型名里有空格被拒 | 模型 ID 通常是 `kimi-k3` 这种带 `-` 的写法，请到控制台复制准确的模型 ID |
| 正在用的终端窗口突然报错 / 自己换了模型 | Claude Code 会**热加载** `settings.json`：已经打开的窗口也会立刻改用新配置。配置可用时只是切换模型；配置有误时那些窗口会一起报错——重开窗口或用 `-Provider restore` 恢复 |
| 404 | Base URL 写错：要带 `/anthropic` 之类的后缀，且**不要以 `/v1` 结尾**（Claude Code 自己会拼 `/v1/messages`） |
| 401 | API Key 不对，或 Key 和端点不配套（Coding Plan 的 Key 只能配 Coding Plan 端点） |
| 400 | 多半是模型名不对：到控制台查当前模型名，改 `-Model` 重跑 |
| 429 | 额度不足/限流：Key 是通的 |
| 配了不生效 | 看 `-Provider show` 输出：系统环境变量里若存在 `ANTHROPIC_*`，会覆盖 settings.json，需先删掉 |
| 文件带 BOM | 某些版本会报 403。`-Provider show` 会提示；重跑一遍本脚本会写成无 BOM |
| 想换厂商 | 再跑一次向导选别的；想退回上一份配置用 `-Provider restore` |

## 目录

- `setup.ps1` — 主脚本（Windows PowerShell 5.1+，UTF-8 with BOM）
- `run.bat` — 双击启动器（纯 ASCII，调用 setup.ps1）
- `README.md`
- `LICENSE` — MIT

## 许可

MIT
