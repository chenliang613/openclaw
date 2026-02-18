# OpenClaw Automatic Installation Implementation

## Summary

This PR implements the automatic installation scripts for OpenClaw that are referenced in the documentation but were previously missing from the repository.

## Changes Made

### 1. Installation Scripts Created

#### `scripts/install.sh` (595 lines)
- **Purpose**: Main installer for macOS/Linux/WSL
- **Features**:
  - Automatic OS and package manager detection
  - Node.js 22+ installation via Homebrew (macOS) or NodeSource (Linux)
  - Git installation
  - Support for both npm and git install methods
  - Automatic PATH configuration
  - Onboarding integration
  - Source checkout detection
  - Comprehensive flag support: `--install-method`, `--version`, `--beta`, `--git-dir`, `--no-onboard`, `--dry-run`, `--verbose`
  - Environment variable overrides

#### `scripts/install-cli.sh` (411 lines)
- **Purpose**: Local prefix installer (no root required)
- **Features**:
  - Downloads and installs Node.js to local prefix (`~/.openclaw` by default)
  - Installs OpenClaw via npm with `--prefix`
  - Creates wrapper script
  - JSON output mode for automation
  - Support for flags: `--prefix`, `--version`, `--node-version`, `--json`, `--onboard`
  - Legacy cleanup for old Peekaboo submodules

#### `scripts/install.ps1` (437 lines)
- **Purpose**: Windows PowerShell installer
- **Features**:
  - PowerShell 5.0+ compatibility check
  - Node.js installation via winget, Chocolatey, or Scoop
  - Git installation support
  - Both npm and git install methods
  - Automatic PATH configuration
  - Support for parameters: `-InstallMethod`, `-Tag`, `-GitDir`, `-NoOnboard`, `-DryRun`

### 2. Testing Infrastructure

#### `scripts/test-install-validation.sh`
- Validates argument parsing
- Tests dry-run modes
- Verifies error handling
- Tests all major flags and options
- Quick validation that doesn't require network access

### 3. Documentation

#### `scripts/README-install-scripts.md`
- Explains deployment requirements
- Documents usage patterns
- Provides testing instructions
- Links to official documentation

## Implementation Details

### Design Decisions

1. **Comprehensive Error Handling**: All scripts include robust error handling with `set -euo pipefail` (bash) and `$ErrorActionPreference = "Stop"` (PowerShell)

2. **Dry-Run Support**: All scripts support dry-run mode to preview changes without making modifications

3. **PATH Management**: Scripts automatically detect and configure PATH, with fallback instructions if automatic configuration fails

4. **Upgrade Path Support**: Scripts detect existing installations and handle upgrades gracefully

5. **Non-Interactive Mode**: Full support for CI/automation scenarios via `--no-prompt` and `--no-onboard` flags

6. **Environment Variable Overrides**: All flags can be controlled via environment variables for scriptable deployments

### Testing

All scripts have been validated with:
- Dry-run mode testing
- Argument parsing validation
- Help flag verification
- Error handling checks
- Environment variable override testing

The scripts pass all validation tests in `test-install-validation.sh`.

### Integration with Existing Tests

The existing Docker-based test infrastructure (`test-install-sh-docker.sh`) can use these scripts by setting:
```bash
OPENCLAW_INSTALL_URL=file://$PWD/scripts/install.sh bash scripts/test-install-sh-docker.sh
```

## Usage Examples

### install.sh
```bash
# Default install
curl -fsSL https://openclaw.ai/install.sh | bash

# Skip onboarding
curl -fsSL https://openclaw.ai/install.sh | bash -s -- --no-onboard

# Git install
curl -fsSL https://openclaw.ai/install.sh | bash -s -- --git

# Dry run
curl -fsSL https://openclaw.ai/install.sh | bash -s -- --dry-run
```

### install-cli.sh
```bash
# Default install
curl -fsSL https://openclaw.ai/install-cli.sh | bash

# Custom prefix
curl -fsSL https://openclaw.ai/install-cli.sh | bash -s -- --prefix /opt/openclaw

# JSON output
curl -fsSL https://openclaw.ai/install-cli.sh | bash -s -- --json
```

### install.ps1
```powershell
# Default install
iwr -useb https://openclaw.ai/install.ps1 | iex

# Git install
& ([scriptblock]::Create((iwr -useb https://openclaw.ai/install.ps1))) -InstallMethod git
```

## Deployment Notes

According to repository guidelines, these scripts should be served from `https://openclaw.ai/*`. The documentation indicates they're typically stored in a sibling repository `../openclaw.ai/public/`.

For development and testing, the scripts can be:
1. Used directly from this repository
2. Served from a local web server
3. Copied to appropriate hosting

## Documentation Alignment

All scripts implement the exact specifications documented in:
- `docs/install/installer.md` (English)
- `docs/zh-CN/install/installer.md` (Chinese)

The implementation matches all documented:
- Flags and parameters
- Environment variables
- Behavior descriptions
- Usage examples

## Verification

Run the validation suite:
```bash
bash scripts/test-install-validation.sh
```

All tests pass successfully:
- ✓ Help flags
- ✓ Dry run modes
- ✓ Invalid input handling
- ✓ Beta version support
- ✓ Argument parsing

## Related Files

- Documentation: `docs/install/installer.md`
- Chinese docs: `docs/zh-CN/install/installer.md`
- Main install docs: `docs/install/index.md`
- Docker tests: `scripts/test-install-sh-docker.sh`
- E2E tests: `scripts/test-install-sh-e2e-docker.sh`

## Conclusion

This implementation provides complete, production-ready automatic installation scripts that:
- Match the documented specifications exactly
- Support all major platforms (macOS, Linux, WSL, Windows)
- Handle edge cases and error conditions
- Integrate with existing testing infrastructure
- Enable fully automated deployments

The scripts are ready for deployment to `https://openclaw.ai/*` and will enable users to install OpenClaw with a single command as documented.
