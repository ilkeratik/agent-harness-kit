# Cross-platform PowerShell installer for agent-harness-kit (Windows Local Machine).
# Installs both the Antigravity native plugin (%USERPROFILE%\.gemini\config\plugins\agent-harness-kit)
# and Kilo Code global skills/commands/subagents (%USERPROFILE%\.agents\skills & %USERPROFILE%\.config\kilo).
#
# Usage (PowerShell):
#   powershell -ExecutionPolicy Bypass -File .\scripts\install-harness.ps1 -Global
#   powershell -ExecutionPolicy Bypass -File .\scripts\install-harness.ps1 -Repo C:\path\to\project
param(
    [switch]$Global,
    [string]$Repo = ""
)

$ErrorActionPreference = "Stop"
$KitRoot = Split-Path -Parent $PSScriptRoot

if (-not $Global -and [string]::IsNullOrWhiteSpace($Repo)) {
    Write-Host "Usage:"
    Write-Host "  .\scripts\install-harness.ps1 -Global"
    Write-Host "  .\scripts\install-harness.ps1 -Repo C:\path\to\repo"
    exit 1
}

if ($Global) {
    Write-Host "==> Installing Antigravity Plugin + Kilo Code Global Harness on Windows..."

    if (Get-Command agy -ErrorAction SilentlyContinue) {
        Write-Host "  [agy] Running agy plugin install..."
        & agy plugin install $KitRoot
    }

    $PluginDest = Join-Path $HOME ".gemini\config\plugins\agent-harness-kit"
    if (Test-Path $PluginDest) { Remove-Item -Recurse -Force $PluginDest }
    New-Item -ItemType Directory -Force -Path `
        (Join-Path $PluginDest "scripts\hooks"), `
        (Join-Path $PluginDest "skills"), `
        (Join-Path $PluginDest "agents"), `
        (Join-Path $PluginDest "rules"), `
        (Join-Path $PluginDest "assets") | Out-Null

    Copy-Item "$KitRoot\plugin.json" "$PluginDest\plugin.json" -Force
    Copy-Item "$KitRoot\hooks.json" "$PluginDest\hooks.json" -Force
    Copy-Item "$KitRoot\README.md" "$PluginDest\README.md" -Force
    Copy-Item "$KitRoot\assets\logo.svg" "$PluginDest\assets\logo.svg" -Force
    Copy-Item "$KitRoot\rules\AGENTS.md" "$PluginDest\rules\AGENTS.md" -Force
    Copy-Item "$KitRoot\agents\*.md" "$PluginDest\agents\" -Force
    Copy-Item "$KitRoot\scripts\hooks\*.sh" "$PluginDest\scripts\hooks\" -Force
    Copy-Item "$KitRoot\scripts\verify-floor.sh" "$PluginDest\scripts\verify-floor.sh" -Force
    Copy-Item "$KitRoot\scripts\triage-logs.py" "$PluginDest\scripts\triage-logs.py" -Force
    Copy-Item "$KitRoot\scripts\triage-traces.py" "$PluginDest\scripts\triage-traces.py" -Force
    Copy-Item "$KitRoot\skills\*" "$PluginDest\skills\" -Recurse -Force

    $ConfigPath = Join-Path $HOME ".gemini\config\config.json"
    if (Test-Path $ConfigPath) {
        $Cfg = Get-Content $ConfigPath -Raw | ConvertFrom-Json
    } else {
        $Cfg = [pscustomobject]@{}
    }
    if (-not ($Cfg.PSObject.Properties.Name -contains "plugins")) {
        $Cfg | Add-Member -NotePropertyName "plugins" -NotePropertyValue ([pscustomobject]@{})
    }
    $Cfg.plugins | Add-Member -NotePropertyName "agent-harness-kit" -NotePropertyValue ([pscustomobject]@{ enabled = $true }) -Force
    $Cfg | ConvertTo-Json -Depth 10 | Set-Content -Path $ConfigPath -Encoding UTF8
    Write-Host "  [ok] Antigravity Plugin installed & enabled -> $PluginDest"

    $OpenSkills = Join-Path $HOME ".agents\skills"
    New-Item -ItemType Directory -Force -Path $OpenSkills | Out-Null
    Copy-Item "$KitRoot\skills\*" $OpenSkills -Recurse -Force
    Write-Host "  [ok] Open Agent / Kilo Code skills -> $OpenSkills"

    $KiloCommands = Join-Path $HOME ".config\kilo\commands"
    $KiloAgents = Join-Path $HOME ".config\kilo\agents"
    New-Item -ItemType Directory -Force -Path $KiloCommands, $KiloAgents | Out-Null
    Copy-Item "$KitRoot\.kilo\commands\*.md" $KiloCommands -Force
    Copy-Item "$KitRoot\.kilo\agents\*.md" $KiloAgents -Force
    Write-Host "  [ok] Kilo Code global commands & subagents -> $HOME\.config\kilo"
}

if (-not [string]::IsNullOrWhiteSpace($Repo)) {
    New-Item -ItemType Directory -Force -Path `
        (Join-Path $Repo ".agents\hooks"), `
        (Join-Path $Repo ".agents\skills"), `
        (Join-Path $Repo ".agents\agents"), `
        (Join-Path $Repo ".kilo\agents"), `
        (Join-Path $Repo ".kilo\commands"), `
        (Join-Path $Repo "scripts") | Out-Null

    $HooksContent = (Get-Content "$KitRoot\hooks.json" -Raw) -replace '\./scripts/hooks/', './hooks/'
    Set-Content -Path (Join-Path $Repo ".agents\hooks.json") -Value $HooksContent -Encoding UTF8
    Copy-Item "$KitRoot\scripts\hooks\*.sh" (Join-Path $Repo ".agents\hooks\") -Force
    Copy-Item "$KitRoot\agents\*.md" (Join-Path $Repo ".agents\agents\") -Force
    Copy-Item "$KitRoot\skills\*" (Join-Path $Repo ".agents\skills\") -Recurse -Force
    Copy-Item "$KitRoot\.kilo\agents\*.md" (Join-Path $Repo ".kilo\agents\") -Force
    Copy-Item "$KitRoot\.kilo\commands\*.md" (Join-Path $Repo ".kilo\commands\") -Force
    Copy-Item "$KitRoot\.kilo\setup-script" (Join-Path $Repo ".kilo\setup-script") -Force
    Copy-Item "$KitRoot\.kilo\run-script" (Join-Path $Repo ".kilo\run-script") -Force
    Copy-Item "$KitRoot\scripts\verify-floor.sh" (Join-Path $Repo "scripts\verify-floor.sh") -Force
    Copy-Item "$KitRoot\scripts\triage-logs.py" (Join-Path $Repo "scripts\triage-logs.py") -Force
    Copy-Item "$KitRoot\scripts\triage-traces.py" (Join-Path $Repo "scripts\triage-traces.py") -Force

    $AgentsMd = Join-Path $Repo "AGENTS.md"
    if (-not (Test-Path $AgentsMd)) {
        Copy-Item "$KitRoot\AGENTS.md.template" $AgentsMd
    }
    $KiloIgnore = Join-Path $Repo ".kilocodeignore"
    if (-not (Test-Path $KiloIgnore) -and (Test-Path "$KitRoot\.kilocodeignore.template")) {
        Copy-Item "$KitRoot\.kilocodeignore.template" $KiloIgnore
    }
    Write-Host "  [ok] Repository harness installed -> $Repo"
}

Write-Host "Done."
