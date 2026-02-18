#!/usr/bin/env bash
# OpenClaw installer for macOS/Linux/WSL
# Usage: curl -fsSL https://openclaw.ai/install.sh | bash
# See: https://docs.openclaw.ai/install/installer

set -euo pipefail

# ==================== Configuration ====================

DEFAULT_INSTALL_METHOD="npm"
DEFAULT_VERSION="latest"
DEFAULT_GIT_DIR="${HOME}/openclaw"
PACKAGE_NAME="${OPENCLAW_INSTALL_PACKAGE:-openclaw}"

# Flag defaults
INSTALL_METHOD="${OPENCLAW_INSTALL_METHOD:-$DEFAULT_INSTALL_METHOD}"
VERSION="${OPENCLAW_VERSION:-$DEFAULT_VERSION}"
GIT_DIR="${OPENCLAW_GIT_DIR:-$DEFAULT_GIT_DIR}"
GIT_UPDATE="${OPENCLAW_GIT_UPDATE:-1}"
NO_PROMPT="${OPENCLAW_NO_PROMPT:-0}"
NO_ONBOARD="${OPENCLAW_NO_ONBOARD:-0}"
DRY_RUN="${OPENCLAW_DRY_RUN:-0}"
VERBOSE="${OPENCLAW_VERBOSE:-0}"
BETA="${OPENCLAW_BETA:-0}"
NPM_LOGLEVEL="${OPENCLAW_NPM_LOGLEVEL:-error}"
export SHARP_IGNORE_GLOBAL_LIBVIPS="${SHARP_IGNORE_GLOBAL_LIBVIPS:-1}"

# ==================== Helper Functions ====================

log() {
  echo "==> $*"
}

error() {
  echo "ERROR: $*" >&2
}

run() {
  if [[ "$DRY_RUN" == "1" ]]; then
    echo "[DRY-RUN] $*"
  else
    if [[ "$VERBOSE" == "1" ]]; then
      set -x
    fi
    "$@"
    if [[ "$VERBOSE" == "1" ]]; then
      set +x
    fi
  fi
}

detect_os() {
  local os=""
  if [[ "$OSTYPE" == "darwin"* ]]; then
    os="macos"
  elif [[ "$OSTYPE" == "linux-gnu"* ]] || [[ "$OSTYPE" == "linux"* ]]; then
    os="linux"
  else
    error "Unsupported OS: $OSTYPE"
    exit 1
  fi
  echo "$os"
}

has_command() {
  command -v "$1" >/dev/null 2>&1
}

# ==================== Package Manager Detection ====================

detect_package_manager() {
  if has_command apt-get; then
    echo "apt"
  elif has_command dnf; then
    echo "dnf"
  elif has_command yum; then
    echo "yum"
  elif has_command brew; then
    echo "brew"
  else
    echo "none"
  fi
}

# ==================== Node.js Installation ====================

get_node_version() {
  if has_command node; then
    node --version | sed 's/^v//'
  else
    echo ""
  fi
}

check_node_version() {
  local current_version="$1"
  local required_major="22"
  
  if [[ -z "$current_version" ]]; then
    return 1
  fi
  
  local major_version="${current_version%%.*}"
  if [[ "$major_version" -ge "$required_major" ]]; then
    return 0
  else
    return 1
  fi
}

install_node() {
  local os="$1"
  local pm="$2"
  
  log "Installing Node.js 22..."
  
  if [[ "$os" == "macos" ]]; then
    if [[ "$pm" == "brew" ]]; then
      run brew install node@22 || run brew install node
    else
      # Install Homebrew first
      log "Installing Homebrew..."
      if [[ "$DRY_RUN" != "1" ]]; then
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
      else
        echo "[DRY-RUN] Install Homebrew"
      fi
      run brew install node
    fi
  elif [[ "$os" == "linux" ]]; then
    case "$pm" in
      apt)
        log "Installing Node.js via NodeSource (apt)..."
        if [[ "$DRY_RUN" != "1" ]]; then
          curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
        else
          echo "[DRY-RUN] Setup NodeSource repository"
        fi
        run sudo apt-get update
        run sudo apt-get install -y nodejs
        ;;
      dnf|yum)
        log "Installing Node.js via NodeSource ($pm)..."
        if [[ "$DRY_RUN" != "1" ]]; then
          curl -fsSL https://rpm.nodesource.com/setup_22.x | sudo bash -
        else
          echo "[DRY-RUN] Setup NodeSource repository"
        fi
        run sudo "$pm" install -y nodejs
        ;;
      *)
        error "Cannot install Node.js: no supported package manager found"
        exit 1
        ;;
    esac
  fi
}

# ==================== Git Installation ====================

install_git() {
  local os="$1"
  local pm="$2"
  
  if has_command git; then
    return 0
  fi
  
  log "Installing Git..."
  
  if [[ "$os" == "macos" ]]; then
    if [[ "$pm" == "brew" ]]; then
      run brew install git
    else
      error "Git is required. Please install Xcode Command Line Tools: xcode-select --install"
      exit 1
    fi
  elif [[ "$os" == "linux" ]]; then
    case "$pm" in
      apt)
        run sudo apt-get update
        run sudo apt-get install -y git
        ;;
      dnf|yum)
        run sudo "$pm" install -y git
        ;;
      *)
        error "Cannot install Git: no supported package manager found"
        exit 1
        ;;
    esac
  fi
}

# ==================== Installation Methods ====================

install_via_npm() {
  local version="$1"
  local npm_flags=""
  
  log "Installing $PACKAGE_NAME@$version via npm..."
  
  # Check if npm prefix is writable
  local npm_prefix
  npm_prefix="$(npm prefix -g 2>/dev/null || echo "")"
  
  if [[ -n "$npm_prefix" && ! -w "$npm_prefix" ]]; then
    log "npm global prefix ($npm_prefix) is not writable"
    # Try to set user-writable prefix
    if [[ ! -d "$HOME/.npm-global" ]]; then
      run mkdir -p "$HOME/.npm-global"
    fi
    run npm config set prefix "$HOME/.npm-global"
    
    # Add to PATH
    local npm_bin="$HOME/.npm-global/bin"
    if [[ ":$PATH:" != *":$npm_bin:"* ]]; then
      export PATH="$npm_bin:$PATH"
      
      # Add to shell rc files
      for rc_file in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile"; do
        if [[ -f "$rc_file" ]] && ! grep -q ".npm-global/bin" "$rc_file"; then
          if [[ "$DRY_RUN" != "1" ]]; then
            echo "" >> "$rc_file"
            echo "# Added by OpenClaw installer" >> "$rc_file"
            echo "export PATH=\"\$HOME/.npm-global/bin:\$PATH\"" >> "$rc_file"
            log "Added npm path to $rc_file"
          else
            echo "[DRY-RUN] Add npm path to $rc_file"
          fi
        fi
      done
    fi
  fi
  
  run npm install -g "${PACKAGE_NAME}@${version}" --loglevel="$NPM_LOGLEVEL"
}

install_via_git() {
  local git_dir="$1"
  local update="$2"
  
  if [[ -d "$git_dir" ]]; then
    if [[ "$update" == "1" ]]; then
      log "Updating existing repository at $git_dir..."
      run cd "$git_dir"
      run git pull --rebase origin main
    else
      log "Using existing repository at $git_dir (skipping update)"
      run cd "$git_dir"
    fi
  else
    log "Cloning OpenClaw repository to $git_dir..."
    run git clone https://github.com/openclaw/openclaw.git "$git_dir"
    run cd "$git_dir"
  fi
  
  # Install dependencies and build
  if ! has_command pnpm; then
    log "Installing pnpm..."
    run npm install -g pnpm
  fi
  
  log "Installing dependencies..."
  run pnpm install
  
  log "Building UI..."
  run pnpm ui:build
  
  log "Building CLI..."
  run pnpm build
  
  # Create wrapper script
  local wrapper_dir="$HOME/.local/bin"
  local wrapper_path="$wrapper_dir/$PACKAGE_NAME"
  
  run mkdir -p "$wrapper_dir"
  
  if [[ "$DRY_RUN" != "1" ]]; then
    cat > "$wrapper_path" <<EOF
#!/usr/bin/env bash
exec node "$git_dir/openclaw.mjs" "\$@"
EOF
    chmod +x "$wrapper_path"
    log "Created wrapper at $wrapper_path"
  else
    echo "[DRY-RUN] Create wrapper at $wrapper_path"
  fi
  
  # Add to PATH if needed
  if [[ ":$PATH:" != *":$wrapper_dir:"* ]]; then
    export PATH="$wrapper_dir:$PATH"
    
    for rc_file in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile"; do
      if [[ -f "$rc_file" ]] && ! grep -q ".local/bin" "$rc_file"; then
        if [[ "$DRY_RUN" != "1" ]]; then
          echo "" >> "$rc_file"
          echo "# Added by OpenClaw installer" >> "$rc_file"
          echo "export PATH=\"\$HOME/.local/bin:\$PATH\"" >> "$rc_file"
          log "Added $wrapper_dir to PATH in $rc_file"
        else
          echo "[DRY-RUN] Add $wrapper_dir to PATH in $rc_file"
        fi
      fi
    done
  fi
}

# ==================== Post-Install ====================

run_doctor() {
  if [[ "$DRY_RUN" == "1" ]]; then
    echo "[DRY-RUN] openclaw doctor --non-interactive"
    return 0
  fi
  
  if has_command "$PACKAGE_NAME"; then
    log "Running doctor check..."
    "$PACKAGE_NAME" doctor --non-interactive 2>/dev/null || true
  fi
}

run_onboarding() {
  if [[ "$NO_ONBOARD" == "1" ]]; then
    return 0
  fi
  
  if [[ "$DRY_RUN" == "1" ]]; then
    echo "[DRY-RUN] openclaw onboard --install-daemon"
    return 0
  fi
  
  if ! has_command "$PACKAGE_NAME"; then
    error "Cannot run onboarding: $PACKAGE_NAME command not found"
    return 1
  fi
  
  # Check if we're in a TTY
  if [[ -t 0 ]]; then
    log "Starting onboarding..."
    "$PACKAGE_NAME" onboard --install-daemon || true
  else
    log "Skipping onboarding (no TTY)"
  fi
}

# ==================== Source Checkout Detection ====================

detect_source_checkout() {
  if [[ -f "package.json" ]] && [[ -f "pnpm-workspace.yaml" ]]; then
    if grep -q "\"name\": \"$PACKAGE_NAME\"" package.json 2>/dev/null; then
      return 0
    fi
  fi
  return 1
}

prompt_install_method() {
  if [[ "$NO_PROMPT" == "1" ]] || [[ ! -t 0 ]]; then
    return
  fi
  
  echo ""
  echo "OpenClaw repository detected in current directory."
  echo "Choose install method:"
  echo "  1) Use this checkout (git method)"
  echo "  2) Install globally via npm (recommended)"
  echo ""
  read -p "Enter choice [1-2]: " -r choice
  
  case "$choice" in
    1)
      INSTALL_METHOD="git"
      GIT_DIR="$(pwd)"
      ;;
    2)
      INSTALL_METHOD="npm"
      ;;
    *)
      error "Invalid choice"
      exit 2
      ;;
  esac
}

# ==================== CLI Argument Parsing ====================

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --install-method|--method)
        INSTALL_METHOD="$2"
        shift 2
        ;;
      --npm)
        INSTALL_METHOD="npm"
        shift
        ;;
      --git|--github)
        INSTALL_METHOD="git"
        shift
        ;;
      --version)
        VERSION="$2"
        shift 2
        ;;
      --beta)
        BETA="1"
        shift
        ;;
      --git-dir|--dir)
        GIT_DIR="$2"
        shift 2
        ;;
      --no-git-update)
        GIT_UPDATE="0"
        shift
        ;;
      --no-prompt)
        NO_PROMPT="1"
        shift
        ;;
      --no-onboard)
        NO_ONBOARD="1"
        shift
        ;;
      --onboard)
        NO_ONBOARD="0"
        shift
        ;;
      --dry-run)
        DRY_RUN="1"
        shift
        ;;
      --verbose)
        VERBOSE="1"
        NPM_LOGLEVEL="notice"
        shift
        ;;
      --help|-h)
        cat <<EOF
OpenClaw Installer

Usage: $0 [options]

Options:
  --install-method npm|git    Install method (default: npm)
  --npm                       Shortcut for --install-method npm
  --git, --github             Shortcut for --install-method git
  --version <version>         npm version or dist-tag (default: latest)
  --beta                      Use beta dist-tag if available
  --git-dir <path>            Git checkout directory (default: ~/openclaw)
  --no-git-update             Skip git pull for existing checkout
  --no-prompt                 Disable prompts
  --no-onboard                Skip onboarding
  --onboard                   Enable onboarding
  --dry-run                   Print actions without applying changes
  --verbose                   Enable debug output
  --help, -h                  Show this help

Environment Variables:
  OPENCLAW_INSTALL_METHOD     Install method (npm|git)
  OPENCLAW_VERSION            npm version or dist-tag
  OPENCLAW_BETA               Use beta if available (0|1)
  OPENCLAW_GIT_DIR            Git checkout directory
  OPENCLAW_GIT_UPDATE         Toggle git updates (0|1)
  OPENCLAW_NO_PROMPT          Disable prompts (1)
  OPENCLAW_NO_ONBOARD         Skip onboarding (1)
  OPENCLAW_DRY_RUN            Dry run mode (1)
  OPENCLAW_VERBOSE            Debug mode (1)
  OPENCLAW_NPM_LOGLEVEL       npm log level (error|warn|notice)
  SHARP_IGNORE_GLOBAL_LIBVIPS Control sharp/libvips (default: 1)

Examples:
  # Default install
  curl -fsSL https://openclaw.ai/install.sh | bash

  # Skip onboarding
  curl -fsSL https://openclaw.ai/install.sh | bash -s -- --no-onboard

  # Git install
  curl -fsSL https://openclaw.ai/install.sh | bash -s -- --git

  # Dry run
  curl -fsSL https://openclaw.ai/install.sh | bash -s -- --dry-run

EOF
        exit 0
        ;;
      *)
        error "Unknown option: $1"
        echo "Use --help for usage information"
        exit 2
        ;;
    esac
  done
  
  # Validate install method
  if [[ "$INSTALL_METHOD" != "npm" ]] && [[ "$INSTALL_METHOD" != "git" ]]; then
    error "Invalid install method: $INSTALL_METHOD (must be 'npm' or 'git')"
    exit 2
  fi
  
  # Handle beta flag
  if [[ "$BETA" == "1" ]]; then
    # Try beta, fallback to latest if not available
    if npm view "${PACKAGE_NAME}@beta" version >/dev/null 2>&1; then
      VERSION="beta"
    else
      log "Beta version not available, using latest"
      VERSION="latest"
    fi
  fi
}

# ==================== Main ====================

main() {
  parse_args "$@"
  
  log "OpenClaw Installer"
  log "Install method: $INSTALL_METHOD"
  if [[ "$DRY_RUN" == "1" ]]; then
    log "DRY RUN MODE - no changes will be made"
  fi
  
  # Detect source checkout
  if detect_source_checkout; then
    prompt_install_method
  fi
  
  # Detect OS and package manager
  local os
  os="$(detect_os)"
  log "Detected OS: $os"
  
  local pm
  pm="$(detect_package_manager)"
  if [[ "$pm" != "none" ]]; then
    log "Package manager: $pm"
  fi
  
  # Check/install Node.js
  local node_version
  node_version="$(get_node_version)"
  
  if check_node_version "$node_version"; then
    log "Node.js $node_version is installed"
  else
    if [[ -n "$node_version" ]]; then
      log "Node.js $node_version is too old (need 22+)"
    fi
    install_node "$os" "$pm"
    node_version="$(get_node_version)"
    if ! check_node_version "$node_version"; then
      error "Failed to install Node.js 22+"
      exit 1
    fi
    log "Node.js $node_version installed successfully"
  fi
  
  # Check/install Git
  install_git "$os" "$pm"
  log "Git is installed"
  
  # Perform installation
  case "$INSTALL_METHOD" in
    npm)
      install_via_npm "$VERSION"
      ;;
    git)
      install_via_git "$GIT_DIR" "$GIT_UPDATE"
      ;;
  esac
  
  # Post-install tasks
  run_doctor
  run_onboarding
  
  log "Installation complete!"
  log ""
  log "To get started, run:"
  log "  $PACKAGE_NAME --help"
  log ""
  log "If '$PACKAGE_NAME' is not found, add to PATH:"
  if [[ "$INSTALL_METHOD" == "npm" ]]; then
    log "  export PATH=\"\$HOME/.npm-global/bin:\$PATH\""
  else
    log "  export PATH=\"\$HOME/.local/bin:\$PATH\""
  fi
  log ""
  log "Then open a new terminal or run: source ~/.bashrc (or ~/.zshrc)"
}

main "$@"
