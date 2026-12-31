<#
  Claude Code 国产模型一键配置（setup.ps1）
  把 Claude Code（官方 CLI）接到国内官方 Anthropic 兼容端点：
    DeepSeek / 智谱 GLM / Kimi / MiniMax / 阿里云百炼（通义千问）/ 火山方舟 Coding Plan / 自定义

  做的事：改 %USERPROFILE%\.claude\settings.json 的 env 块 + %USERPROFILE%\.claude.json 的
  hasCompletedOnboarding，改之前先备份，可一键恢复。
  用法：双击 run.bat，或在本目录执行
        powershell -NoProfile -ExecutionPolicy Bypass -File .\setup.ps1
        powershell -NoProfile -ExecutionPolicy Bypass -File .\setup.ps1 -Provider deepseek -ApiKey sk-xxx -Model deepseek-flash
#>
[CmdletBinding()]
param(
  [ValidateSet('deepseek','zhipu','kimi','minimax','qwen','volc','custom','list','show','restore','help')]
  [string]$Provider,
  [string]$ApiKey,
  [string]$Model,
  [string]$BaseUrl,
  [string]$ConfigDir = (Join-Path $env:USERPROFILE '.claude'),
  [string]$ClaudeJson = (Join-Path $env:USERPROFILE '.claude.json'),
  [switch]$TestOnly,
  [switch]$DryRun,
  [switch]$Yes,
  [switch]$NoTest
)

$ErrorActionPreference = 'Stop'
try { $ProgressPreference = 'SilentlyContinue' } catch {}
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false) } catch {}

# ---------- 厂商预设（端点/模型会更新，以官方文档为准；模型名可在向导里改） ----------
$Presets = [ordered]@{
  'deepseek' = [pscustomobject]@{
    Label = 'DeepSeek'
    Base  = 'https://api.deepseek.com/anthropic'
    Model = 'deepseek-flash'
    Hint  = '模型示例：deepseek-flash、deepseek-v4-pro[1m] 等（以控制台/官方文档为准）'
    Doc   = 'https://api-docs.deepseek.com/zh-cn/quick_start/agent_integrations/claude_code'
  }
  'zhipu' = [pscustomobject]@{
    Label = '智谱 GLM'
    Base  = 'https://open.bigmodel.cn/api/anthropic'
    Model = 'glm-5.4'
    Hint  = '模型名更新很快（glm-5.x，可带 [1m] 后缀），以官方文档为准；国际版端点 https://api.z.ai/api/anthropic'
    Doc   = 'https://docs.bigmodel.cn/cn/guide/coding/claude_code'
  }
  'kimi' = [pscustomobject]@{
    Label = 'Kimi（月之暗面）'
    Base  = 'https://api.moonshot.cn/anthropic'
    Model = 'kimi-k3'
    Hint  = '模型示例：kimi-k3、kimi-k2.7-code 等（以 platform.moonshot.cn 文档为准）；Coding Plan 端点 https://api.kimi.com/coding/'
    Doc   = 'https://platform.moonshot.cn/docs'
  }
  'minimax' = [pscustomobject]@{
    Label = 'MiniMax'
    Base  = 'https://api.minimaxi.com/anthropic'
    Model = 'MiniMax-M3.1-Flash[1m]'
    Hint  = '模型示例：MiniMax-M3.1-Flash[1m] 等（以 platform.minimaxi.com 文档为准）'
    Doc   = 'https://platform.minimaxi.com/docs'
  }
  'qwen' = [pscustomobject]@{
    Label = '阿里云百炼（通义千问）'
    Base  = 'https://dashscope.aliyuncs.com/apps/anthropic'
    Model = 'qwen3.7-max'
    Hint  = '百炼按量计费（北京）：https://dashscope.aliyuncs.com/apps/anthropic；Coding Plan 用 https://coding.dashscope.aliyuncs.com/apps/anthropic（Key 要配套）。旧地址 /api/v2/apps/claude-code-proxy 已废弃'
    Doc   = 'https://help.aliyun.cn/zh/model-studio/claude-code'
  }
  'volc' = [pscustomobject]@{
    Label = '火山方舟 Coding Plan（豆包等）'
    Base  = 'https://ark.cn-beijing.volces.com/api/coding'
    Model = 'ark-code-latest'
    Hint  = 'Base URL 必须是 .../api/coding（不要用 /api/v3）；模型填 ark-code-latest 可在控制台切换'
    Doc   = 'https://docs.volcengine.com/docs/82379/1928261'
  }
  'custom' = [pscustomobject]@{
    Label = '自定义（任意 Anthropic 兼容端点）'
    Base  = ''
    Model = ''
    Hint  = 'Base URL 写到你自己的 Anthropic 兼容端点（不要带 /v1），模型名填端点支持的模型'
    Doc   = ''
  }
}

$SlotKeys = @(
  'ANTHROPIC_MODEL',
  'ANTHROPIC_DEFAULT_OPUS_MODEL','ANTHROPIC_DEFAULT_SONNET_MODEL','ANTHROPIC_DEFAULT_HAIKU_MODEL',
  'ANTHROPIC_DEFAULT_OPUS_MODEL_NAME','ANTHROPIC_DEFAULT_SONNET_MODEL_NAME','ANTHROPIC_DEFAULT_HAIKU_MODEL_NAME',
  'CLAUDE_CODE_SUBAGENT_MODEL'
)

function Write-Title([string]$t) { Write-Host ""; Write-Host "== $t ==" -ForegroundColor Cyan }
function Mask-Secret([string]$s) {
  if ([string]::IsNullOrEmpty($s)) { return '(空)' }
  if ($s.Length -le 8) { return ('*' * $s.Length) }
  return $s.Substring(0, 4) + '****' + $s.Substring($s.Length - 4)
}

function Show-Presets {
  Write-Title '可选厂商（预设，模型名可在下一步改）'
  $i = 1
  foreach ($k in $Presets.Keys) {
    if ($k -eq 'custom') { continue }
    $p = $Presets[$k]
    Write-Host ("  {0}) {1}" -f $i, $p.Label) -ForegroundColor White
    Write-Host ("     端点: {0}" -f $p.Base) -ForegroundColor DarkGray
    Write-Host ("     模型: {0}" -f $p.Model) -ForegroundColor DarkGray
    $i++
  }
  Write-Host "  7) 自定义 Anthropic 兼容端点"
  Write-Host ""
  Write-Host "提示：模型名和端点会随厂商更新，以官方控制台/文档为准（脚本最后会给出各厂商文档链接）。" -ForegroundColor Yellow
}

function Show-Usage {
  Write-Host @"
Claude Code 国产模型一键配置

用法：
  powershell -NoProfile -ExecutionPolicy Bypass -File .\setup.ps1            # 交互向导
  ... -Provider deepseek -ApiKey sk-xxx -Model deepseek-flash                # 非交互
  ... -Provider list                    # 列出预设
  ... -Provider show                    # 查看当前配置（Key 打码）
  ... -Provider restore                 # 用最近一次备份恢复
  其他开关：-TestOnly（只测连通性不写入） -DryRun（只预览不写入） -NoTest（不测直接写） -Yes（测试失败也继续写）
  可选：-ConfigDir <dir>（默认 %USERPROFILE%\.claude） -ClaudeJson <file>（默认 %USERPROFILE%\.claude.json）
"@
}

function Read-Secret([string]$prompt) {
  if ([Console]::IsInputRedirected) { return (Read-Host $prompt) }
  $sec = Read-Host $prompt -AsSecureString
  $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
  try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b) }
  finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
}

function Test-Endpoint([string]$base, [string]$key, [string]$model) {
  $url = ($base.TrimEnd('/')) + '/v1/messages'
  $payload = @{
    model      = $model
    max_tokens = 16
    messages   = @(@{ role = 'user'; content = 'ping' })
  } | ConvertTo-Json -Depth 6 -Compress
  $bytes = [Text.Encoding]::UTF8.GetBytes($payload)
  $headers = @{
    'x-api-key'         = $key
    'authorization'     = "Bearer $key"
    'anthropic-version' = '2023-06-01'
  }
  try {
    $r = Invoke-WebRequest -Uri $url -Method Post -Headers $headers -Body $bytes -ContentType 'application/json; charset=utf-8' -TimeoutSec 30 -UseBasicParsing
    $ctype = ''
    try { $ctype = [string]$r.Headers['Content-Type'] } catch {}
    return [pscustomobject]@{ Status = [int]$r.StatusCode; Ok = $true; Text = [string]$r.Content; ContentType = $ctype }
  } catch {
    $ex = $_.Exception
    $resp = $null
    try { $resp = $ex.Response } catch {}
    $body = ''
    try {
      if ($_.ErrorDetails) {
        if ($_.ErrorDetails.Message) { $body = [string]$_.ErrorDetails.Message }
        elseif ($_.ErrorDetails -is [string]) { $body = [string]$_.ErrorDetails }
      }
    } catch {}
    if ($resp) {
      $code = 0
      try { $code = [int]$resp.StatusCode } catch {}
      if (-not $body) {
        try {
          $reader = New-Object System.IO.StreamReader($resp.GetResponseStream(), [Text.Encoding]::UTF8)
          $body = $reader.ReadToEnd()
        } catch {}
      }
      return [pscustomobject]@{ Status = $code; Ok = $false; Text = $body }
    }
    if ($body) { return [pscustomobject]@{ Status = 0; Ok = $false; Text = $body } }
    return [pscustomobject]@{ Status = 0; Ok = $false; Text = $ex.Message }
  }
}

function Summarize-Body([string]$text) {
  if ([string]::IsNullOrEmpty($text)) { return '' }
  try {
    $j = $text | ConvertFrom-Json
    if ($j.error -and $j.error.message) { return [string]$j.error.message }
    if ($j.message) { return [string]$j.message }
    if ($j.content -and $j.content.Count -gt 0 -and $j.content[0].text) { return ('收到回复: ' + [string]$j.content[0].text) }
  } catch {}
  $t = ($text -replace '\s+', ' ').Trim()
  if ($t.Length -gt 200) { $t = $t.Substring(0, 200) + '…' }
  return $t
}

function Test-ApiBody([string]$text) {
  # 判断响应体是不是「Anthropic 兼容 API 的 JSON」——只看 HTTP 200 不够：
  # 控制台/官网网页被 POST 时也会返回 200 + HTML（nginx），那是地址填错了。
  $res = [pscustomobject]@{ IsJson = $false; LooksLikeApi = $false; IsHtml = $false; ErrorMsg = '' }
  if ([string]::IsNullOrWhiteSpace($text)) { return $res }
  $t = $text.TrimStart([char]0xFEFF, [char]32, [char]9, [char]13, [char]10)
  if ($t -match '(?i)^<(!doctype|html|head|body|\?xml)') { $res.IsHtml = $true; return $res }
  try { $j = $t | ConvertFrom-Json } catch { return $res }
  $res.IsJson = $true
  if ($j.error) {
    if ($j.error -is [string]) { $res.ErrorMsg = [string]$j.error }
    elseif ($j.error.message) { $res.ErrorMsg = [string]$j.error.message }
    else { try { $res.ErrorMsg = ($j.error | ConvertTo-Json -Compress -Depth 4) } catch { $res.ErrorMsg = 'error' } }
    return $res
  }
  if ($j.content -or $j.choices -or $j.type -eq 'message' -or ($j.id -and ($j.model -or $j.role))) { $res.LooksLikeApi = $true }
  return $res
}

function Describe-Test($r) {
  $info = Summarize-Body $r.Text
  $body = Test-ApiBody $r.Text
  switch ($r.Status) {
    200 {
      if ($body.IsHtml) { return [pscustomobject]@{ Pass = $false; Msg = "HTTP 200 但返回的是网页（HTML），不是 API 响应 —— Base URL 多半填成了控制台/官网的网页地址（API 端点见官方文档，通常带 /anthropic 这类后缀）：$info" } }
      if (-not $body.IsJson) { return [pscustomobject]@{ Pass = $false; Msg = "HTTP 200 但返回的不是 JSON，不像 Anthropic 兼容端点：$info" } }
      if ($body.ErrorMsg) { return [pscustomobject]@{ Pass = $false; Msg = "HTTP 200 但返回了错误：$($body.ErrorMsg)" } }
      if (-not $body.LooksLikeApi) { return [pscustomobject]@{ Pass = $false; Msg = "HTTP 200 且是 JSON，但不像 Anthropic 兼容响应（缺 content / type 等字段）：$info" } }
      return [pscustomobject]@{ Pass = $true;  Msg = "连通成功 ✔  ($info)" }
    }
    429 {
      if (-not $body.IsJson) { return [pscustomobject]@{ Pass = $false; Msg = "HTTP 429 且返回的不是 API JSON（地址可能不对）：$info" } }
      return [pscustomobject]@{ Pass = $true;  Msg = "端点可达，但被限流/额度不足 (429)：$info" }
    }
    400 { return [pscustomobject]@{ Pass = $false; Msg = "请求被拒 (400)，多半是模型名不对：$info" } }
    401 { return [pscustomobject]@{ Pass = $false; Msg = "认证失败 (401)：API Key 不对，或 Key 和端点不配套：$info" } }
    403 { return [pscustomobject]@{ Pass = $false; Msg = "无权限 (403)：Key 没开通这个服务，或余额/额度问题：$info" } }
    404 { return [pscustomobject]@{ Pass = $false; Msg = "找不到接口 (404)：Base URL 写错了（要带 /anthropic 这类后缀，且不能以 /v1 结尾）：$info" } }
    0   { return [pscustomobject]@{ Pass = $false; Msg = "连不上：$info（检查网络/代理/Base URL）" } }
    default { return [pscustomobject]@{ Pass = $false; Msg = "HTTP $($r.Status)：$info" } }
  }
}

function Read-TextFile([string]$path) {
  $raw = [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8)
  if ($raw.Length -gt 0 -and $raw[0] -eq [char]0xFEFF) { $raw = $raw.Substring(1) }
  return $raw
}

function Get-Prop($obj, [string]$name) {
  if ($null -eq $obj) { return $null }
  $p = $obj.PSObject.Properties[$name]
  if ($p) { return $p.Value }
  return $null
}

function Show-Current {
  $settingsPath = Join-Path $ConfigDir 'settings.json'
  Write-Title "当前配置：$settingsPath"
  if (-not (Test-Path -LiteralPath $settingsPath)) { Write-Host '  (还没有 settings.json)' -ForegroundColor Yellow }
  else {
    $rawBytes = [IO.File]::ReadAllBytes($settingsPath)
    if ($rawBytes.Length -ge 3 -and $rawBytes[0] -eq 0xEF -and $rawBytes[1] -eq 0xBB -and $rawBytes[2] -eq 0xBF) { Write-Host '  ⚠ 文件带 BOM —— 有些版本会因此报 403，建议本脚本重写一遍。' -ForegroundColor Yellow }
    $raw = Read-TextFile $settingsPath
    try {
      $obj = $raw | ConvertFrom-Json
      $envObj = Get-Prop $obj 'env'
      if ($envObj) {
        foreach ($p in $envObj.PSObject.Properties) {
          $v = [string]$p.Value
          if ($p.Name -match '(TOKEN|KEY|SECRET)') { $v = Mask-Secret $v }
          Write-Host ("  {0} = {1}" -f $p.Name, $v)
        }
      } else { Write-Host '  (没有 env 块)' -ForegroundColor Yellow }
    } catch { Write-Host ("  ⚠ settings.json 解析失败：{0}" -f $_.Exception.Message) -ForegroundColor Red }
  }
  Write-Title "Claude 引导标记：$ClaudeJson"
  if (Test-Path -LiteralPath $ClaudeJson) {
    try {
      $cj = (Read-TextFile $ClaudeJson) | ConvertFrom-Json
      Write-Host ("  hasCompletedOnboarding = {0}" -f (Get-Prop $cj 'hasCompletedOnboarding'))
    } catch { Write-Host '  ⚠ 解析失败' -ForegroundColor Red }
  } else { Write-Host '  (还没有 .claude.json)' -ForegroundColor Yellow }
  Write-Host ""
  Write-Host '系统环境变量里的 ANTHROPIC_*（若存在会覆盖 settings.json）：' -ForegroundColor DarkGray
  $any = $false
  foreach ($n in @('ANTHROPIC_BASE_URL','ANTHROPIC_AUTH_TOKEN','ANTHROPIC_API_KEY','ANTHROPIC_MODEL')) {
    $u = [Environment]::GetEnvironmentVariable($n, 'User'); $m = [Environment]::GetEnvironmentVariable($n, 'Machine')
    if ($u) { Write-Host ("  [User] $n = " + (Mask-Secret $u)) -ForegroundColor Yellow; $any = $true }
    if ($m) { Write-Host ("  [Machine] $n = " + (Mask-Secret $m)) -ForegroundColor Yellow; $any = $true }
  }
  if (-not $any) { Write-Host '  (无)' -ForegroundColor DarkGray }
}

function Restore-Backup {
  $settingsPath = Join-Path $ConfigDir 'settings.json'
  $baks = @()
  if (Test-Path -LiteralPath $ConfigDir) { $baks = @(Get-ChildItem -LiteralPath $ConfigDir -Filter 'settings.json.bak-*' | Sort-Object LastWriteTime -Descending) }
  if ($baks.Count -eq 0) { Write-Host '找不到 settings.json.bak-* 备份，无法恢复。' -ForegroundColor Yellow; return $false }
  $latest = $baks[0]
  Copy-Item -LiteralPath $latest.FullName -Destination $settingsPath -Force
  Write-Host ("已用备份恢复 settings.json：{0}" -f $latest.Name) -ForegroundColor Green
  $cjDir = Split-Path -Parent $ClaudeJson
  $cjName = Split-Path -Leaf $ClaudeJson
  $cjBaks = @()
  if ($cjDir -and (Test-Path -LiteralPath $cjDir)) { $cjBaks = @(Get-ChildItem -LiteralPath $cjDir -Filter ($cjName + '.bak-*') -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending) }
  if ($cjBaks.Count -gt 0) {
    Copy-Item -LiteralPath $cjBaks[0].FullName -Destination $ClaudeJson -Force
    Write-Host ("已用备份恢复 {0}：{1}" -f $cjName, $cjBaks[0].Name) -ForegroundColor Green
  }
  return $true
}

function Save-MergedJson {
  param(
    [string]$Path,
    [scriptblock]$Mutate,
    [string]$Stamp
  )
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  $obj = $null
  if (Test-Path -LiteralPath $Path) {
    $raw = Read-TextFile $Path
    if ($raw.Trim().Length -gt 0) {
      try { $obj = $raw | ConvertFrom-Json }
      catch { throw "现有文件不是合法 JSON，已中止、未做任何修改：$Path（$($_.Exception.Message)）" }
    }
    Copy-Item -LiteralPath $Path -Destination ($Path + '.bak-' + $Stamp) -Force
  }
  if ($null -eq $obj) { $obj = [pscustomobject]@{} }
  $obj = & $Mutate $obj
  $json = $obj | ConvertTo-Json -Depth 32
  $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
  [IO.File]::WriteAllText($Path, $json, $utf8NoBom)
}

# ============================== 主流程 ==============================
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

if (-not $Provider) {
  # 交互向导
  Write-Host "  Claude Code 国产模型一键配置" -ForegroundColor Cyan
  Write-Host "  （只改 Claude Code 的配置：接国内官方 Anthropic 兼容端点）" -ForegroundColor DarkGray
  Show-Presets
  $first = $true
  while ($true) {
    $choice = Read-Host '请选择 [1-7]，(s) 查看当前配置，(r) 恢复备份，(q) 退出'
    switch -Regex ($choice.Trim()) {
      '^[1-6]$' { $keys = @($Presets.Keys); $Provider = $keys[[int]$choice - 1]; break }
      '^7$'     { $Provider = 'custom'; break }
      '^[sS]$'  { Show-Current; continue }
      '^[rR]$'  { Restore-Backup | Out-Null; continue }
      '^[qQ]$'  { exit 0 }
      default   { Write-Host '输入无效，请重新选择。' -ForegroundColor Yellow; continue }
    }
    break
  }
}

if ($Provider -eq 'list')   { Show-Presets; exit 0 }
if ($Provider -eq 'show')   { Show-Current; exit 0 }
if ($Provider -eq 'restore') { if (Restore-Backup) { exit 0 } else { exit 1 } }
if ($Provider -eq 'help')   { Show-Usage; exit 0 }

$p = $Presets[$Provider]
if (-not $p) { Write-Host "未知的厂商：$Provider" -ForegroundColor Red; exit 2 }

$interactive = (-not $PSBoundParameters.ContainsKey('ApiKey')) -and (-not $ApiKey)
Write-Title ("配置：{0}" -f $p.Label)
if ($p.Hint) { Write-Host ("提示：" + $p.Hint) -ForegroundColor DarkGray }

if (-not $BaseUrl) { $BaseUrl = $p.Base }
if (-not $Model)   { $Model   = $p.Model }
if ($interactive) {
  $in = Read-Host ("Base URL [{0}]" -f $BaseUrl)
  if ($in.Trim()) { $BaseUrl = $in.Trim() }
  $in = Read-Host ("模型名 [{0}]" -f $Model)
  if ($in.Trim()) { $Model = $in.Trim() }
  if (-not $ApiKey) { $ApiKey = Read-Secret 'API Key（粘贴后回车，输入不显示）' }
  if (-not $ApiKey) { $ApiKey = Read-Secret 'API Key 不能为空，请再输入一次' }
} elseif (-not $ApiKey) {
  Write-Host '缺少 -ApiKey（API Key）。' -ForegroundColor Red; exit 2
}

$BaseUrl = $BaseUrl.Trim().TrimEnd('/')
$Model = $Model.Trim()
if (-not $Model) { Write-Host '模型名不能为空：请用 -Model 指定，或到厂商控制台查到模型名。' -ForegroundColor Red; exit 2 }
if ($BaseUrl -notmatch '^https://') { Write-Host "Base URL 必须以 https:// 开头：$BaseUrl" -ForegroundColor Red; exit 2 }
if ($BaseUrl -match '/v1(/messages)?$') {
  Write-Host "Base URL 不要以 /v1 结尾：Claude Code 会自己拼 /v1/messages，请去掉末尾的 /v1。" -ForegroundColor Red
  exit 2
}
if ($BaseUrl -match '[?#]') {
  Write-Host "Base URL 里带了 ? 或 # 参数，看起来是浏览器地址栏里的网页地址，不是 API 端点：$BaseUrl" -ForegroundColor Red
  Write-Host '请到厂商官方文档里找 Anthropic 兼容端点（通常形如 https://api.xxx.com/anthropic）。' -ForegroundColor Yellow
  exit 2
}
if ($BaseUrl -match '/(console|login|signin|signup|dashboard|account)(/|$)') {
  Write-Host "Base URL 看起来是控制台/登录网页，不是 API 端点：$BaseUrl" -ForegroundColor Red
  Write-Host '请到厂商官方文档里找 Anthropic 兼容端点（通常形如 https://api.xxx.com/anthropic）。' -ForegroundColor Yellow
  exit 2
}
if ($Model -match '\s') {
  Write-Host "模型名里不能有空格：`"$Model`"（API 的模型 ID 通常用 - 连接，例如 kimi-k3）。请到厂商控制台复制准确的模型 ID。" -ForegroundColor Red
  exit 2
}

Write-Host ("  Base URL : {0}" -f $BaseUrl)
Write-Host ("  模型     : {0}" -f $Model)
Write-Host ("  API Key  : {0}" -f (Mask-Secret $ApiKey))

$testPass = $true
$testDone = $false
if (-not $NoTest -and -not $DryRun) {
  Write-Title '连通性测试'
  $r = Test-Endpoint -base $BaseUrl -key $ApiKey -model $Model
  $d = Describe-Test $r
  $testDone = $true
  $testPass = $d.Pass
  if ($d.Pass) { Write-Host ("  " + $d.Msg) -ForegroundColor Green }
  else { Write-Host ("  " + $d.Msg) -ForegroundColor Red }
}

if ($TestOnly) {
  if (-not $testDone) { Write-Host '  （-TestOnly 与 -NoTest 同时给出，什么都没做）' -ForegroundColor Yellow; exit 2 }
  if ($testPass) { exit 0 } else { exit 1 }
}

if (-not $testPass -and -not $Yes) {
  if (-not $interactive) { Write-Host '连通性测试没通过，未写入。修好后重试，或加 -Yes 强制写入。' -ForegroundColor Red; exit 1 }
  $ans = Read-Host '连通性测试没通过，仍然写入配置吗？(y/N)'
  if ($ans.Trim() -notmatch '^[yY]') { Write-Host '已取消，未做修改。' -ForegroundColor Yellow; exit 1 }
}

$settingsPath = Join-Path $ConfigDir 'settings.json'
if ($DryRun) {
  Write-Title 'Dry-Run（不会写入任何文件）'
  Write-Host ("  将写入：{0}" -f $settingsPath)
  Write-Host "  env 将设置：ANTHROPIC_BASE_URL / ANTHROPIC_AUTH_TOKEN / ANTHROPIC_MODEL / ANTHROPIC_DEFAULT_{OPUS,SONNET,HAIKU}_MODEL / CLAUDE_CODE_SUBAGENT_MODEL / CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1"
  Write-Host ("  将移除：env 里的 ANTHROPIC_API_KEY（避免和新配置冲突）")
  Write-Host ("  将确保：{0} 的 hasCompletedOnboarding = true" -f $ClaudeJson)
  exit 0
}

# 检查系统环境变量冲突（只提醒，不改）
foreach ($n in @('ANTHROPIC_BASE_URL','ANTHROPIC_AUTH_TOKEN','ANTHROPIC_API_KEY','ANTHROPIC_MODEL')) {
  if ([Environment]::GetEnvironmentVariable($n, 'User') -or [Environment]::GetEnvironmentVariable($n, 'Machine')) {
    Write-Host ("⚠ 系统环境变量里设置了 $n，它会覆盖 settings.json；如配置不生效请先去掉它。" ) -ForegroundColor Yellow
  }
}

Write-Title '写入配置'
try {
Save-MergedJson -Path $settingsPath -Stamp $stamp -Mutate {
  param($obj)
  $envMap = [ordered]@{}
  $oldEnv = Get-Prop $obj 'env'
  if ($oldEnv) { foreach ($prop in $oldEnv.PSObject.Properties) { $envMap[$prop.Name] = $prop.Value } }
  $envMap['ANTHROPIC_BASE_URL'] = $BaseUrl
  $envMap['ANTHROPIC_AUTH_TOKEN'] = $ApiKey
  if ($envMap.Contains('ANTHROPIC_API_KEY')) { $envMap.Remove('ANTHROPIC_API_KEY') }
  foreach ($k in $SlotKeys) { $envMap[$k] = $Model }
  $envMap['CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC'] = '1'
  Add-Member -InputObject $obj -MemberType NoteProperty -Name 'env' -Value ([pscustomobject]$envMap) -Force
  return $obj
}
Write-Host ("  ✔ {0}" -f $settingsPath) -ForegroundColor Green
$sbak = $settingsPath + '.bak-' + $stamp
if (Test-Path -LiteralPath $sbak) { Write-Host ("    （原文件已备份：{0}）" -f (Split-Path -Leaf $sbak)) -ForegroundColor DarkGray }

Save-MergedJson -Path $ClaudeJson -Stamp $stamp -Mutate {
  param($obj)
  Add-Member -InputObject $obj -MemberType NoteProperty -Name 'hasCompletedOnboarding' -Value $true -Force
  return $obj
}
Write-Host ("  ✔ {0}（hasCompletedOnboarding = true）" -f $ClaudeJson) -ForegroundColor Green
} catch {
  Write-Host ("  ✘ 写入失败：" + $_.Exception.Message) -ForegroundColor Red
  exit 1
}

Write-Title '完成'
Write-Host "下一步：重开一个终端运行  claude  ，进去后输入 /status 能看到 ANTHROPIC_BASE_URL 就是你刚配的地址。" -ForegroundColor White
Write-Host "注意：Claude Code 会热加载 settings.json —— 已经打开的 Claude Code 窗口会立刻改用新配置；如果新配置不可用，那些窗口也会开始报错，重开或跑 -Provider restore 即可恢复。" -ForegroundColor Yellow
Write-Host "想换厂商：再跑一次本脚本选别的。想撤回：跑  setup.ps1 -Provider restore" -ForegroundColor DarkGray
if ($p.Doc) { Write-Host ("厂商文档（模型名以它为准）：{0}" -f $p.Doc) -ForegroundColor DarkGray }
if (-not $testPass) { Write-Host '注意：这次连通性测试没通过，配置是强制写入的。' -ForegroundColor Yellow }
exit 0
