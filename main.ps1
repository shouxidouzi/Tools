# Chat-DeepSeek.ps1
function global:chat {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    $API_URL = "https://api.deepseek.com/chat/completions"
    $API_KEY = $env:DEEPSEEK_API_KEY
    if (-not $API_KEY) {
        Write-Host "错误: 环境变量 DEEPSEEK_API_KEY 未设置"
        Write-Host "请先运行: `$env:DEEPSEEK_API_KEY='你的key'"
        return
    }

    $Model           = "deepseek-v4-flash"
    $ThinkingEnabled = $false
    $ReasoningEffort = "high"
    $MaxHistory      = 40
    $Messages        = @()

    Write-Host "=== DeepSeek API 对话工具 ==="
    Write-Host "当前模型: $Model"
    Write-Host "深度思考: $(if ($ThinkingEnabled) {'开启'} else {'关闭'})"
    Write-Host "输入 /help 查看可用命令`n"

    while ($true) {
        $userInput = Read-Host "你"
        if ([string]::IsNullOrWhiteSpace($userInput)) { continue }

        switch -Regex ($userInput.Trim()) {
            "^/reset$" { $Messages = @(); Write-Host "对话历史已清空"; continue }
            "^/help$" {
                Write-Host "/help                帮助"
                Write-Host "/reset               清空历史"
                Write-Host "/change think        开启深度思考"
                Write-Host "/change nothink      关闭深度思考"
                Write-Host "/change think high   思考强度 high"
                Write-Host "/change think max    思考强度 max"
                Write-Host "/change flash        Flash 模型"
                Write-Host "/change pro          Pro 模型"
                Write-Host "/change pro think max Pro + 思考 max"
                Write-Host "/exit                退出"
                continue
            }
            "^/exit$" { Write-Host "退出对话"; break }
            "^/change pro think max$" { $Model="deepseek-v4-pro"; $ThinkingEnabled=$true; $ReasoningEffort="max"; Write-Host "已切换: Pro + think max"; continue }
            "^/change pro think$" { $Model="deepseek-v4-pro"; $ThinkingEnabled=$true; Write-Host "已切换: Pro + think on"; continue }
            "^/change pro$" { $Model="deepseek-v4-pro"; Write-Host "已切换: Pro"; continue }
            "^/change flash$" { $Model="deepseek-v4-flash"; Write-Host "已切换: Flash"; continue }
            "^/change think max$" { $ThinkingEnabled=$true; $ReasoningEffort="max"; Write-Host "已切换: think max"; continue }
            "^/change think high$" { $ThinkingEnabled=$true; $ReasoningEffort="high"; Write-Host "已切换: think high"; continue }
            "^/change think$" { $ThinkingEnabled=$true; Write-Host "已切换: think on"; continue }
            "^/change nothink$" { $ThinkingEnabled=$false; Write-Host "已切换: think off"; continue }
            default {
                $Messages += @{role="user"; content=$userInput}
                $body = @{
                    model    = $Model
                    messages = @(@{role="system"; content="You are a helpful assistant."}) + $Messages
                    stream   = $true
                }
                if ($ThinkingEnabled) {
                    $body.thinking = @{type="enabled"}
                    $body.reasoning_effort = $ReasoningEffort
                } else {
                    $body.thinking = @{type="disabled"}
                }

                $maxMsgs = $MaxHistory * 2
                if ($body.messages.Count -gt ($maxMsgs + 1)) {
                    $body.messages = @($body.messages[0]) + $body.messages[-$maxMsgs..-1]
                }

                $json = $body | ConvertTo-Json -Depth 10
                $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)

                Write-Host -NoNewline "LLM: "
                $full = ""; $reasoning = ""

                try {
                    $req = [System.Net.WebRequest]::Create($API_URL)
                    $req.Method = "POST"
                    $req.ContentType = "application/json; charset=utf-8"
                    $req.Accept = "text/event-stream"
                    $req.Headers.Add("Authorization", "Bearer $API_KEY")
                    $reqStream = $req.GetRequestStream()
                    $reqStream.Write($bytes, 0, $bytes.Length)
                    $reqStream.Close()

                    $res = $req.GetResponse()
                    $resStream = $res.GetResponseStream()
                    $reader = New-Object System.IO.StreamReader($resStream, [System.Text.Encoding]::UTF8)
                    $thinkingStarted = $false

                    while (($line = $reader.ReadLine()) -ne $null) {
                        if ($line.StartsWith("data: ")) {
                            $d = $line.Substring(6)
                            if ($d -eq "[DONE]") { break }
                            try {
                                $chunk = $d | ConvertFrom-Json
                                $delta = $chunk.choices[0].delta
                                if ($delta.reasoning_content) {
                                    $reasoning += $delta.reasoning_content
                                    if (-not $thinkingStarted) {
                                        $thinkingStarted = $true
                                        Write-Host -NoNewline "`n[思考中] "
                                    }
                                    Write-Host -NoNewline $delta.reasoning_content
                                }
                                if ($delta.content) {
                                    if ($thinkingStarted -and $reasoning.Length -gt 0) {
                                        Write-Host ""
                                        Write-Host "--- 思考结束 ---"
                                        Write-Host -NoNewline "LLM: "
                                        $thinkingStarted = $false
                                    }
                                    $full += $delta.content
                                    Write-Host -NoNewline $delta.content
                                }
                            } catch {}
                        }
                    }
                    $reader.Close(); $resStream.Close(); $res.Close()
                    Write-Host ""
                    $Messages += @{role="assistant"; content=$full}
                    Write-Host ""
                }
                catch [System.Net.WebException] {
                    Write-Host "`nAPI 错误: HTTP $([int]$_.Exception.Response.StatusCode)"
                    if ($Messages.Count -gt 0) { $Messages = $Messages[0..($Messages.Count - 2)] }
                }
                catch {
                    Write-Host "`n请求出错: $($_.Exception.Message)"
                    if ($Messages.Count -gt 0) { $Messages = $Messages[0..($Messages.Count - 2)] }
                }
            }
        }
    }
}