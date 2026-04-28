@echo off
echo === DeepSeek Chat 一键安装 ===
echo.

:: 设置 API Key
set /p API_KEY="请输入你的 DeepSeek API Key: "
setx DEEPSEEK_API_KEY "%API_KEY%"
echo API Key 已保存。

:: 获取脚本所在目录
set SCRIPT_DIR=%~dp0

:: 检查 PowerShell profile 目录
powershell -Command "if (!(Test-Path $PROFILE)) { New-Item -Force -Type File -Path $PROFILE | Out-Null }"

:: 将脚本路径注入 profile
powershell -Command "$profilePath = [Environment]::GetFolderPath('MyDocuments') + '\WindowsPowerShell\Microsoft.PowerShell_profile.ps1'; $scriptPath = '%SCRIPT_DIR%Chat-DeepSeek.ps1'; if (-not (Select-String -Path $profilePath -Pattern 'Chat-DeepSeek.ps1' -SimpleMatch)) { Add-Content -Path $profilePath -Value \". '$scriptPath'\" }"

echo.
echo 安装完成！请重新打开 PowerShell 或 CMD，输入 chat 开始使用。
echo （如果未生效，请手动执行: . Chat-DeepSeek.ps1）
pause
