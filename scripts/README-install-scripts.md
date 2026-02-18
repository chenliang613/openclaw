# OpenClaw Installation Scripts

This directory contains the installation scripts for OpenClaw that are referenced in the documentation at https://docs.openclaw.ai/install/installer.

## Scripts

- **install.sh** - Main installer for macOS/Linux/WSL
- **install-cli.sh** - Local prefix installer (no root required)
- **install.ps1** - Windows PowerShell installer

## Deployment

According to the repository guidelines, these scripts should be served from `https://openclaw.ai/*`:

- `install.sh` → `https://openclaw.ai/install.sh`
- `install-cli.sh` → `https://openclaw.ai/install-cli.sh`
- `install.ps1` → `https://openclaw.ai/install.ps1`

In production deployments, these scripts are typically stored in a sibling repository `../openclaw.ai` (e.g., `openclaw.ai/public/install.sh`). If that repository doesn't exist in your environment, you can:

1. **Serve from this repo directly** - Host these scripts from a web server pointing to `scripts/`
2. **Copy to hosting** - Copy these scripts to your web hosting service
3. **Use locally** - Run the scripts directly from this repository for development

## Usage

### install.sh

```bash
# Default install
curl -fsSL https://openclaw.ai/install.sh | bash

# Skip onboarding
curl -fsSL https://openclaw.ai/install.sh | bash -s -- --no-onboard

# Git install
curl -fsSL https://openclaw.ai/install.sh | bash -s -- --git

# Local testing
bash scripts/install.sh --dry-run --no-onboard
```

### install-cli.sh

```bash
# Default install
curl -fsSL https://openclaw.ai/install-cli.sh | bash

# Custom prefix
curl -fsSL https://openclaw.ai/install-cli.sh | bash -s -- --prefix /opt/openclaw

# Local testing
bash scripts/install-cli.sh --help
```

### install.ps1

```powershell
# Default install
iwr -useb https://openclaw.ai/install.ps1 | iex

# Git install
& ([scriptblock]::Create((iwr -useb https://openclaw.ai/install.ps1))) -InstallMethod git
```

## Testing

Run the validation test suite:

```bash
bash scripts/test-install-validation.sh
```

Run Docker-based smoke tests (requires Docker and network access):

```bash
# Smoke test (requires actual installer URL or local server)
OPENCLAW_INSTALL_URL=file://$PWD/scripts/install.sh bash scripts/test-install-sh-docker.sh
```

## Development

When modifying these scripts:

1. Update the corresponding documentation in `docs/install/installer.md`
2. Run validation tests: `bash scripts/test-install-validation.sh`
3. Test with dry-run mode before actual installation
4. Ensure all flags and environment variables work as documented

## See Also

- [Installer documentation](https://docs.openclaw.ai/install/installer)
- [Install methods](https://docs.openclaw.ai/install/)
- [Updating OpenClaw](https://docs.openclaw.ai/install/updating)
