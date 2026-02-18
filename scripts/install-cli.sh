#!/usr/bin/env bash
# OpenClaw CLI installer with local Node.js runtime
# Usage: curl -fsSL https://openclaw.ai/install-cli.sh | bash
# See: https://docs.openclaw.ai/install/installer

set -euo pipefail

# ==================== Configuration ====================

DEFAULT_PREFIX="$HOME/.openclaw"
DEFAULT_VERSION="latest"
DEFAULT_NODE_VERSION="22.22.0"
PACKAGE_NAME="${OPENCLAW_INSTALL_PACKAGE:-openclaw}"

# Flag defaults
PREFIX="${OPENCLAW_PREFIX:-$DEFAULT_PREFIX}"
VERSION="${OPENCLAW_VERSION:-$DEFAULT_VERSION}"
NODE_VERSION="${OPENCLAW_NODE_VERSION:-$DEFAULT_NODE_VERSION}"
NO_ONBOARD="${OPENCLAW_NO_ONBOARD:-1}"
JSON_OUTPUT="${OPENCLAW_JSON_OUTPUT:-0}"
SET_NPM_PREFIX="${OPENCLAW_SET_NPM_PREFIX:-0}"
NPM_LOGLEVEL="${OPENCLAW_NPM_LOGLEVEL:-error}"
export SHARP_IGNORE_GLOBAL_LIBVIPS="${SHARP_IGNORE_GLOBAL_LIBVIPS:-1}"

# Legacy cleanup path
GIT_DIR="${OPENCLAW_GIT_DIR:-}"

# ==================== Helper Functions ====================

log() {
  if [[ "$JSON_OUTPUT" == "1" ]]; then
    printf '{"type":"log","message":"%s"}\n' "$*"
  else
    echo "==> $*"
  fi
}

error() {
  if [[ "$JSON_OUTPUT" == "1" ]]; then
    printf '{"type":"error","message":"%s"}\n' "$*"
  else
    echo "ERROR: $*" >&2
  fi
}

emit_event() {
  if [[ "$JSON_OUTPUT" == "1" ]]; then
    printf '{"type":"%s"}\n' "$1"
  fi
}

has_command() {
  command -v "$1" >/dev/null 2>&1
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

detect_arch() {
  local arch
  arch="$(uname -m)"
  case "$arch" in
    x86_64|amd64)
      echo "x64"
      ;;
    aarch64|arm64)
      echo "arm64"
      ;;
    *)
      error "Unsupported architecture: $arch"
      exit 1
      ;;
  esac
}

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

install_node_local() {
  local os="$1"
  local arch="$2"
  local node_dir="$PREFIX/tools/node-v$NODE_VERSION"
  
  if [[ -d "$node_dir" ]] && [[ -x "$node_dir/bin/node" ]]; then
    log "Node.js $NODE_VERSION already installed at $node_dir"
    return 0
  fi
  
  log "Installing Node.js $NODE_VERSION to $node_dir..."
  emit_event "node_install_start"
  
  mkdir -p "$PREFIX/tools"
  
  local node_tarball="node-v${NODE_VERSION}-${os}-${arch}.tar.xz"
  local node_url="https://nodejs.org/dist/v${NODE_VERSION}/${node_tarball}"
  local temp_file="$PREFIX/tools/${node_tarball}"
  
  log "Downloading Node.js from $node_url..."
  curl -fsSL "$node_url" -o "$temp_file"
  
  # Extract tarball
  log "Extracting Node.js..."
  tar -xJf "$temp_file" -C "$PREFIX/tools"
  
  # Remove tarball
  rm -f "$temp_file"
  
  # Verify installation
  if [[ ! -x "$node_dir/bin/node" ]]; then
    error "Node.js installation failed"
    exit 1
  fi
  
  emit_event "node_install_complete"
  log "Node.js $NODE_VERSION installed successfully"
}

# ==================== Git Installation ====================

install_git() {
  local os="$1"
  local pm="$2"
  
  if has_command git; then
    log "Git is already installed"
    return 0
  fi
  
  log "Installing Git..."
  emit_event "git_install_start"
  
  if [[ "$os" == "macos" ]]; then
    if [[ "$pm" == "brew" ]]; then
      brew install git
    else
      error "Git is required. Please install Xcode Command Line Tools: xcode-select --install"
      exit 1
    fi
  elif [[ "$os" == "linux" ]]; then
    case "$pm" in
      apt)
        sudo apt-get update
        sudo apt-get install -y git
        ;;
      dnf|yum)
        sudo "$pm" install -y git
        ;;
      *)
        error "Cannot install Git: no supported package manager found"
        exit 1
        ;;
    esac
  fi
  
  emit_event "git_install_complete"
  log "Git installed successfully"
}

# ==================== OpenClaw Installation ====================

install_openclaw() {
  local node_bin="$PREFIX/tools/node-v$NODE_VERSION/bin"
  local npm="$node_bin/npm"
  
  log "Installing $PACKAGE_NAME@$VERSION..."
  emit_event "openclaw_install_start"
  
  # Install with npm using --prefix
  PATH="$node_bin:$PATH" "$npm" install \
    --prefix "$PREFIX" \
    --loglevel="$NPM_LOGLEVEL" \
    "${PACKAGE_NAME}@${VERSION}"
  
  emit_event "openclaw_install_complete"
  
  # Create wrapper script
  local wrapper_dir="$PREFIX/bin"
  local wrapper_path="$wrapper_dir/$PACKAGE_NAME"
  
  mkdir -p "$wrapper_dir"
  
  cat > "$wrapper_path" <<EOF
#!/usr/bin/env bash
export PATH="$node_bin:\$PATH"
exec "$node_bin/node" "$PREFIX/lib/node_modules/$PACKAGE_NAME/openclaw.mjs" "\$@"
EOF
  
  chmod +x "$wrapper_path"
  log "Created wrapper at $wrapper_path"
  
  # Add to PATH if needed
  if [[ ":$PATH:" != *":$wrapper_dir:"* ]]; then
    export PATH="$wrapper_dir:$PATH"
    
    log "Add $wrapper_dir to your PATH:"
    log "  export PATH=\"$wrapper_dir:\$PATH\""
    
    # Try to add to shell rc files
    for rc_file in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile"; do
      if [[ -f "$rc_file" ]] && ! grep -q "$wrapper_dir" "$rc_file"; then
        echo "" >> "$rc_file"
        echo "# Added by OpenClaw installer" >> "$rc_file"
        echo "export PATH=\"$wrapper_dir:\$PATH\"" >> "$rc_file"
        log "Added to $rc_file"
      fi
    done
  fi
}

# ==================== Legacy Cleanup ====================

cleanup_legacy() {
  if [[ -n "$GIT_DIR" ]] && [[ -d "$GIT_DIR/Peekaboo" ]]; then
    log "Cleaning up legacy Peekaboo submodule..."
    rm -rf "$GIT_DIR/Peekaboo"
  fi
}

# ==================== Post-Install ====================

run_onboarding() {
  if [[ "$NO_ONBOARD" == "1" ]]; then
    return 0
  fi
  
  local wrapper_path="$PREFIX/bin/$PACKAGE_NAME"
  
  if [[ ! -x "$wrapper_path" ]]; then
    error "Cannot run onboarding: $wrapper_path not found"
    return 1
  fi
  
  # Check if we're in a TTY
  if [[ -t 0 ]]; then
    log "Starting onboarding..."
    "$wrapper_path" onboard --install-daemon || true
  else
    log "Skipping onboarding (no TTY)"
  fi
}

# ==================== CLI Argument Parsing ====================

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --prefix)
        PREFIX="$2"
        shift 2
        ;;
      --version)
        VERSION="$2"
        shift 2
        ;;
      --node-version)
        NODE_VERSION="$2"
        shift 2
        ;;
      --json)
        JSON_OUTPUT="1"
        shift
        ;;
      --onboard)
        NO_ONBOARD="0"
        shift
        ;;
      --no-onboard)
        NO_ONBOARD="1"
        shift
        ;;
      --set-npm-prefix)
        SET_NPM_PREFIX="1"
        shift
        ;;
      --help|-h)
        cat <<EOF
OpenClaw CLI Installer (Local Prefix)

Usage: $0 [options]

Options:
  --prefix <path>      Install prefix (default: ~/.openclaw)
  --version <ver>      OpenClaw version or dist-tag (default: latest)
  --node-version <ver> Node version (default: 22.22.0)
  --json               Emit NDJSON events
  --onboard            Run openclaw onboard after install
  --no-onboard         Skip onboarding (default)
  --set-npm-prefix     Force npm prefix to ~/.npm-global if not writable
  --help, -h           Show this help

Environment Variables:
  OPENCLAW_PREFIX              Install prefix
  OPENCLAW_VERSION             OpenClaw version or dist-tag
  OPENCLAW_NODE_VERSION        Node version
  OPENCLAW_NO_ONBOARD          Skip onboarding (1)
  OPENCLAW_NPM_LOGLEVEL        npm log level (error|warn|notice)
  OPENCLAW_GIT_DIR             Legacy cleanup lookup path
  SHARP_IGNORE_GLOBAL_LIBVIPS  Control sharp/libvips (default: 1)

Examples:
  # Default install
  curl -fsSL https://openclaw.ai/install-cli.sh | bash

  # Custom prefix + version
  curl -fsSL https://openclaw.ai/install-cli.sh | bash -s -- --prefix /opt/openclaw --version latest

  # JSON output for automation
  curl -fsSL https://openclaw.ai/install-cli.sh | bash -s -- --json --prefix /opt/openclaw

  # Run onboarding
  curl -fsSL https://openclaw.ai/install-cli.sh | bash -s -- --onboard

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
}

# ==================== Main ====================

main() {
  parse_args "$@"
  
  emit_event "install_start"
  log "OpenClaw CLI Installer"
  log "Prefix: $PREFIX"
  log "OpenClaw version: $VERSION"
  log "Node version: $NODE_VERSION"
  
  # Detect OS and architecture
  local os arch pm
  os="$(detect_os)"
  arch="$(detect_arch)"
  pm="$(detect_package_manager)"
  
  log "Detected: $os ($arch)"
  
  # Handle npm prefix setting for Linux non-root installs
  if [[ "$SET_NPM_PREFIX" == "1" ]] && [[ "$os" == "linux" ]]; then
    if [[ -n "$(npm prefix -g 2>/dev/null || true)" ]]; then
      local npm_prefix
      npm_prefix="$(npm prefix -g)"
      if [[ ! -w "$npm_prefix" ]]; then
        log "Setting npm prefix to ~/.npm-global..."
        mkdir -p "$HOME/.npm-global"
        npm config set prefix "$HOME/.npm-global"
        export PATH="$HOME/.npm-global/bin:$PATH"
      fi
    fi
  fi
  
  # Install local Node.js
  install_node_local "$os" "$arch"
  
  # Install Git
  install_git "$os" "$pm"
  
  # Legacy cleanup
  cleanup_legacy
  
  # Install OpenClaw
  install_openclaw
  
  # Post-install tasks
  run_onboarding
  
  emit_event "install_complete"
  log "Installation complete!"
  log ""
  log "To get started, add to your PATH:"
  log "  export PATH=\"$PREFIX/bin:\$PATH\""
  log ""
  log "Then run:"
  log "  $PACKAGE_NAME --help"
  
  if [[ "$JSON_OUTPUT" == "1" ]]; then
    printf '{"type":"result","prefix":"%s","node_version":"%s","openclaw_version":"%s"}\n' \
      "$PREFIX" "$NODE_VERSION" "$VERSION"
  fi
}

main "$@"
