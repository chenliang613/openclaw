# OpenClaw installer for Windows (PowerShell)
# Usage: iwr -useb https://openclaw.ai/install.ps1 | iex
# See: https://docs.openclaw.ai/install/installer

param(
    [string]$InstallMethod = $env:OPENCLAW_INSTALL_METHOD,
    [string]$Tag = "latest",
    [string]$GitDir = $env:OPENCLAW_GIT_DIR,
    [switch]$NoOnboard,
    [switch]$NoGitUpdate,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

# ==================== Configuration ====================

$PackageName = if ($env:OPENCLAW_INSTALL_PACKAGE) { $env:OPENCLAW_INSTALL_PACKAGE } else { "openclaw" }
$DefaultGitDir = Join-Path $env:USERPROFILE "openclaw"

if (-not $InstallMethod) {
    $InstallMethod = "npm"
}

if (-not $GitDir) {
    $GitDir = if ($env:OPENCLAW_GIT_DIR) { $env:OPENCLAW_GIT_DIR } else { $DefaultGitDir }
}

if ($env:OPENCLAW_NO_ONBOARD -eq "1") {
    $NoOnboard = $true
}

if ($env:OPENCLAW_GIT_UPDATE -eq "0") {
    $NoGitUpdate = $true
}

if ($env:OPENCLAW_DRY_RUN -eq "1") {
    $DryRun = $true
}

# ==================== Helper Functions ====================

function Write-Log {
    param([string]$Message)
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Write-Error-Log {
    param([string]$Message)
    Write-Host "ERROR: $Message" -ForegroundColor Red
}

function Test-Command {
    param([string]$Command)
    $null -ne (Get-Command $Command -ErrorAction SilentlyContinue)
}

function Invoke-DryRun {
    param([scriptblock]$Action, [string]$Description)
    if ($DryRun) {
        Write-Host "[DRY-RUN] $Description" -ForegroundColor Yellow
    } else {
        & $Action
    }
}

# ==================== Node.js Installation ====================

function Get-NodeVersion {
    if (Test-Command "node") {
        $version = & node --version 2>$null
        if ($version) {
            return $version.TrimStart('v')
        }
    }
    return $null
}

function Test-NodeVersion {
    param([string]$Version)
    
    if (-not $Version) {
        return $false
    }
    
    $major = $Version.Split('.')[0]
    return [int]$major -ge 22
}

function Install-NodeViaWinget {
    Write-Log "Attempting to install Node.js via winget..."
    try {
        winget install -e --id OpenJS.NodeJS.LTS --silent --accept-source-agreements --accept-package-agreements
        return $true
    } catch {
        Write-Log "winget install failed: $_"
        return $false
    }
}

function Install-NodeViaChocolatey {
    Write-Log "Attempting to install Node.js via Chocolatey..."
    
    if (-not (Test-Command "choco")) {
        Write-Log "Installing Chocolatey..."
        if (-not $DryRun) {
            Set-ExecutionPolicy Bypass -Scope Process -Force
            [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072
            Invoke-Expression ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))
        } else {
            Write-Host "[DRY-RUN] Install Chocolatey"
        }
    }
    
    try {
        if (-not $DryRun) {
            choco install nodejs-lts -y
        } else {
            Write-Host "[DRY-RUN] choco install nodejs-lts -y"
        }
        return $true
    } catch {
        Write-Log "Chocolatey install failed: $_"
        return $false
    }
}

function Install-NodeViaScoop {
    Write-Log "Attempting to install Node.js via Scoop..."
    
    if (-not (Test-Command "scoop")) {
        Write-Log "Scoop not found, skipping..."
        return $false
    }
    
    try {
        if (-not $DryRun) {
            scoop install nodejs-lts
        } else {
            Write-Host "[DRY-RUN] scoop install nodejs-lts"
        }
        return $true
    } catch {
        Write-Log "Scoop install failed: $_"
        return $false
    }
}

function Install-Node {
    Write-Log "Installing Node.js 22+..."
    
    # Try winget first
    if (Test-Command "winget") {
        if (Install-NodeViaWinget) {
            # Refresh PATH
            $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
            return
        }
    }
    
    # Try Chocolatey
    if (Install-NodeViaChocolatey) {
        $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
        return
    }
    
    # Try Scoop
    if (Install-NodeViaScoop) {
        $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
        return
    }
    
    Write-Error-Log "Failed to install Node.js. Please install manually from https://nodejs.org"
    exit 1
}

# ==================== Git Installation ====================

function Install-Git {
    if (Test-Command "git") {
        Write-Log "Git is already installed"
        return
    }
    
    if ($InstallMethod -eq "git") {
        Write-Error-Log "Git is required for git install method"
        Write-Host "Please install Git for Windows: https://git-scm.com/download/win"
        exit 1
    }
    
    Write-Log "Git not found, attempting to install..."
    
    if (Test-Command "winget") {
        try {
            winget install -e --id Git.Git --silent --accept-source-agreements --accept-package-agreements
            $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
            return
        } catch {
            Write-Log "winget install failed: $_"
        }
    }
    
    if (Test-Command "choco") {
        try {
            choco install git -y
            $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
            return
        } catch {
            Write-Log "choco install failed: $_"
        }
    }
    
    Write-Log "Could not install Git automatically. It will be installed when needed."
}

# ==================== Installation Methods ====================

function Install-ViaNpm {
    param([string]$Version)
    
    Write-Log "Installing ${PackageName}@${Version} via npm..."
    
    $npmPrefix = npm prefix -g 2>$null
    
    Invoke-DryRun {
        npm install -g "${PackageName}@${Version}"
    } "npm install -g ${PackageName}@${Version}"
    
    # Add npm prefix to PATH if needed
    $npmBin = if ($npmPrefix) { $npmPrefix } else { Join-Path $env:APPDATA "npm" }
    
    if ($env:Path -notlike "*$npmBin*") {
        $currentPath = [System.Environment]::GetEnvironmentVariable("Path", "User")
        if ($currentPath -notlike "*$npmBin*") {
            Write-Log "Adding npm to PATH..."
            if (-not $DryRun) {
                [System.Environment]::SetEnvironmentVariable("Path", "$currentPath;$npmBin", "User")
                $env:Path = "$env:Path;$npmBin"
            } else {
                Write-Host "[DRY-RUN] Add $npmBin to PATH"
            }
        }
    }
}

function Install-ViaGit {
    param([string]$GitDir, [bool]$Update)
    
    if (Test-Path $GitDir) {
        if ($Update) {
            Write-Log "Updating existing repository at $GitDir..."
            Invoke-DryRun {
                Push-Location $GitDir
                git pull --rebase origin main
                Pop-Location
            } "git pull --rebase origin main in $GitDir"
        } else {
            Write-Log "Using existing repository at $GitDir (skipping update)"
        }
    } else {
        Write-Log "Cloning OpenClaw repository to $GitDir..."
        Invoke-DryRun {
            git clone https://github.com/openclaw/openclaw.git $GitDir
        } "git clone https://github.com/openclaw/openclaw.git $GitDir"
    }
    
    if (-not $DryRun) {
        Push-Location $GitDir
    }
    
    # Install pnpm if needed
    if (-not (Test-Command "pnpm")) {
        Write-Log "Installing pnpm..."
        Invoke-DryRun {
            npm install -g pnpm
        } "npm install -g pnpm"
    }
    
    # Install dependencies and build
    Write-Log "Installing dependencies..."
    Invoke-DryRun {
        pnpm install
    } "pnpm install"
    
    Write-Log "Building UI..."
    Invoke-DryRun {
        pnpm ui:build
    } "pnpm ui:build"
    
    Write-Log "Building CLI..."
    Invoke-DryRun {
        pnpm build
    } "pnpm build"
    
    # Create wrapper script
    $wrapperDir = Join-Path $env:USERPROFILE ".local\bin"
    $wrapperPath = Join-Path $wrapperDir "${PackageName}.cmd"
    
    if (-not $DryRun) {
        New-Item -ItemType Directory -Force -Path $wrapperDir | Out-Null
        
        $wrapperContent = @"
@echo off
node "$GitDir\openclaw.mjs" %*
"@
        Set-Content -Path $wrapperPath -Value $wrapperContent
        Write-Log "Created wrapper at $wrapperPath"
        
        Pop-Location
    } else {
        Write-Host "[DRY-RUN] Create wrapper at $wrapperPath"
    }
    
    # Add to PATH if needed
    if ($env:Path -notlike "*$wrapperDir*") {
        $currentPath = [System.Environment]::GetEnvironmentVariable("Path", "User")
        if ($currentPath -notlike "*$wrapperDir*") {
            Write-Log "Adding $wrapperDir to PATH..."
            if (-not $DryRun) {
                [System.Environment]::SetEnvironmentVariable("Path", "$currentPath;$wrapperDir", "User")
                $env:Path = "$env:Path;$wrapperDir"
            } else {
                Write-Host "[DRY-RUN] Add $wrapperDir to PATH"
            }
        }
    }
}

# ==================== Post-Install ====================

function Invoke-Doctor {
    if ($DryRun) {
        Write-Host "[DRY-RUN] openclaw doctor --non-interactive"
        return
    }
    
    if (Test-Command $PackageName) {
        Write-Log "Running doctor check..."
        & $PackageName doctor --non-interactive 2>$null
    }
}

function Invoke-Onboarding {
    if ($NoOnboard) {
        return
    }
    
    if ($DryRun) {
        Write-Host "[DRY-RUN] openclaw onboard --install-daemon"
        return
    }
    
    if (-not (Test-Command $PackageName)) {
        Write-Error-Log "Cannot run onboarding: $PackageName command not found"
        return
    }
    
    Write-Log "Starting onboarding..."
    & $PackageName onboard --install-daemon
}

# ==================== Main ====================

function Main {
    Write-Log "OpenClaw Installer for Windows"
    Write-Log "Install method: $InstallMethod"
    
    if ($DryRun) {
        Write-Log "DRY RUN MODE - no changes will be made"
    }
    
    # Validate install method
    if ($InstallMethod -ne "npm" -and $InstallMethod -ne "git") {
        Write-Error-Log "Invalid install method: $InstallMethod (must be 'npm' or 'git')"
        exit 2
    }
    
    # Check PowerShell version
    if ($PSVersionTable.PSVersion.Major -lt 5) {
        Write-Error-Log "PowerShell 5.0 or later is required"
        exit 1
    }
    
    # Check/install Node.js
    $nodeVersion = Get-NodeVersion
    
    if (Test-NodeVersion $nodeVersion) {
        Write-Log "Node.js $nodeVersion is installed"
    } else {
        if ($nodeVersion) {
            Write-Log "Node.js $nodeVersion is too old (need 22+)"
        }
        Install-Node
        
        # Verify installation
        $nodeVersion = Get-NodeVersion
        if (-not (Test-NodeVersion $nodeVersion)) {
            Write-Error-Log "Failed to install Node.js 22+"
            exit 1
        }
        Write-Log "Node.js $nodeVersion installed successfully"
    }
    
    # Check/install Git
    Install-Git
    
    # Perform installation
    switch ($InstallMethod) {
        "npm" {
            Install-ViaNpm $Tag
        }
        "git" {
            Install-ViaGit $GitDir (-not $NoGitUpdate)
        }
    }
    
    # Post-install tasks
    Invoke-Doctor
    Invoke-Onboarding
    
    Write-Log "Installation complete!"
    Write-Host ""
    Write-Log "To get started, open a new PowerShell window and run:"
    Write-Host "  $PackageName --help" -ForegroundColor Green
    Write-Host ""
    
    if ($InstallMethod -eq "npm") {
        $npmPrefix = npm prefix -g 2>$null
        if ($npmPrefix -and $env:Path -notlike "*$npmPrefix*") {
            Write-Host "Note: If '$PackageName' is not found, add npm to PATH:" -ForegroundColor Yellow
            Write-Host "  `$env:Path += `";$npmPrefix`"" -ForegroundColor Yellow
        }
    }
}

# Run main function
Main
