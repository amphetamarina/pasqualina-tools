#!/usr/bin/env bash
# Installer for the pasqualina-tools command line binary.
#
# Downloads a release binary for the current OS and architecture, verifies its
# SHA-256 checksum when the release publishes SHA256SUMS.txt, installs it into
# ~/.pasqualina/bin, and adds that directory to the shell PATH. The model GGUF
# is not downloaded here; pasqualina-tools fetches it on first use.
set -euo pipefail

APP="pasqualina-tools"
REPO="${PASQUALINA_TOOLS_REPO:-amphetamarina/pasqualina-tools}"
VERSION="${PASQUALINA_TOOLS_VERSION:-latest}"
INSTALL_DIR="${PASQUALINA_TOOLS_INSTALL_DIR:-$HOME/.pasqualina/bin}"
NO_MODIFY_PATH=false
BINARY_PATH=""
NO_VERIFY=false

say() { printf '%s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<EOF
Pasqualina tools installer

Usage: install.sh [options]

Options:
    -h, --help              Display this help message
    -v, --version VERSION   Install a release tag or version (default: latest)
    -b, --binary PATH       Install a local binary instead of downloading
        --install-dir DIR   Install directory (default: ~/.pasqualina/bin)
        --no-modify-path    Do not update shell configuration files
        --no-verify         Skip SHA-256 checksum verification

Examples:
    curl -fsSL https://raw.githubusercontent.com/$REPO/main/install.sh | bash
    bash install.sh --version v0.1.0
    bash install.sh --binary ./pasqualina-tools
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        -v|--version)
            [[ -n "${2:-}" ]] || die "--version requires a value"
            VERSION="$2"
            shift 2
            ;;
        -b|--binary)
            [[ -n "${2:-}" ]] || die "--binary requires a path"
            BINARY_PATH="$2"
            shift 2
            ;;
        --install-dir)
            [[ -n "${2:-}" ]] || die "--install-dir requires a path"
            INSTALL_DIR="$2"
            shift 2
            ;;
        --no-modify-path)
            NO_MODIFY_PATH=true
            shift
            ;;
        --no-verify)
            NO_VERIFY=true
            shift
            ;;
        *)
            die "unknown option: $1"
            ;;
    esac
done

if [[ -z "${HOME:-}" && "$NO_MODIFY_PATH" == false ]]; then
    die "HOME is not set"
fi

detect_target() {
    local os arch
    case "$(uname -s)" in
        Linux*) os="linux" ;;
        Darwin*) os="macos" ;;
        MINGW*|MSYS*|CYGWIN*) os="windows" ;;
        *) die "unsupported operating system: $(uname -s)" ;;
    esac
    case "$(uname -m)" in
        x86_64|amd64) arch="x86_64" ;;
        arm64|aarch64) arch="arm64" ;;
        *) die "unsupported CPU architecture: $(uname -m)" ;;
    esac
    if [[ "$os" == "macos" && "$arch" != "arm64" ]]; then
        die "macOS x86_64 binaries are not published; use Apple Silicon or build from source"
    fi
    if [[ "$os" == "windows" && "$arch" != "x86_64" ]]; then
        die "Windows arm64 binaries are not published yet"
    fi
    printf '%s-%s' "$os" "$arch"
}

target="$(detect_target)"
bin_name="$APP"
if [[ "$target" == windows-* ]]; then
    bin_name="$APP.exe"
fi
asset="$APP-$target"
if [[ "$target" == windows-* ]]; then
    asset="$asset.exe"
fi

fetch() {
    local url="$1" out="$2"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --retry 3 --connect-timeout 30 -o "$out" "$url"
    elif command -v wget >/dev/null 2>&1; then
        wget -q -O "$out" "$url"
    else
        die "curl or wget is required to download $APP"
    fi
}

file_sha256() {
    local path="$1"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$path" | awk '{print tolower($1)}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$path" | awk '{print tolower($1)}'
    elif command -v openssl >/dev/null 2>&1; then
        openssl dgst -sha256 "$path" | awk '{print tolower($NF)}'
    else
        return 1
    fi
}

tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/pasqualina-tools.XXXXXX")"
staged=""
cleanup() {
    rm -rf "$tmp_dir"
    if [[ -n "${staged:-}" && -e "$staged" ]]; then
        rm -f "$staged"
    fi
}
trap cleanup EXIT

source_binary=""
if [[ -n "$BINARY_PATH" ]]; then
    [[ -f "$BINARY_PATH" ]] || die "binary not found: $BINARY_PATH"
    source_binary="$BINARY_PATH"
    say "Installing local binary $BINARY_PATH"
else
    if [[ "$VERSION" == "latest" ]]; then
        base_url="https://github.com/$REPO/releases/latest/download"
    else
        tag="$VERSION"
        if [[ "$tag" != v* ]]; then
            tag="v$tag"
        fi
        base_url="https://github.com/$REPO/releases/download/$tag"
    fi

    downloaded="$tmp_dir/$asset"
    say "Downloading $APP $VERSION for $target from $REPO"
    fetch "$base_url/$asset" "$downloaded" || die "failed to download $base_url/$asset"

    if [[ "$NO_VERIFY" == false ]]; then
        checksums="$tmp_dir/SHA256SUMS.txt"
        if fetch "$base_url/SHA256SUMS.txt" "$checksums"; then
            expected="$(awk -v name="$asset" '$2 == name { print tolower($1); exit }' "$checksums")"
            if [[ -z "$expected" ]]; then
                die "SHA256SUMS.txt has no entry for $asset"
            fi
            actual="$(file_sha256 "$downloaded" || true)"
            if [[ -z "$actual" ]]; then
                warn "no SHA-256 tool found; skipping checksum verification"
            elif [[ "$actual" != "$expected" ]]; then
                die "checksum mismatch for $asset: expected $expected, got $actual"
            else
                say "Verified SHA-256 checksum for $asset"
            fi
        else
            warn "could not fetch SHA256SUMS.txt; skipping checksum verification"
        fi
    fi
    source_binary="$downloaded"
fi

mkdir -p "$INSTALL_DIR"
staged="$INSTALL_DIR/.$bin_name.tmp.$$"
cp "$source_binary" "$staged"
if [[ "$target" != windows-* ]]; then
    chmod 755 "$staged"
fi
if ! version_output="$("$staged" --version 2>&1)"; then
    die "installed binary failed to run: ${version_output:-no output}"
fi
if [[ "$version_output" != *"$APP"* ]]; then
    die "installed binary did not report $APP: ${version_output:-no output}"
fi
say "Found $version_output"
mv -f "$staged" "$INSTALL_DIR/$bin_name"
staged=""
say "Installed $APP to $INSTALL_DIR/$bin_name"

path_block_marker="# >>> pasqualina-tools >>>"
add_path_block() {
    local file="$1" shell_kind="$2"
    local parent
    parent="$(dirname "$file")"
    mkdir -p "$parent"
    if [[ -f "$file" ]] && grep -Fq "$path_block_marker" "$file"; then
        return 0
    fi
    {
        printf '\n%s\n' "$path_block_marker"
        if [[ "$shell_kind" == "fish" ]]; then
            printf 'set -gx PATH "%s" $PATH\n' "$INSTALL_DIR"
        else
            printf 'export PATH="%s:$PATH"\n' "$INSTALL_DIR"
        fi
        printf '# <<< pasqualina-tools <<<\n'
    } >> "$file"
    say "Added $INSTALL_DIR to PATH in $file"
}

if [[ "$NO_MODIFY_PATH" == false ]]; then
    shell_name="$(basename "${SHELL:-bash}")"
    added_any=false
    for rc in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile"; do
        if [[ -f "$rc" || "$shell_name" == "bash" && "$rc" == "$HOME/.bashrc" || "$shell_name" == "zsh" && "$rc" == "$HOME/.zshrc" ]]; then
            add_path_block "$rc" "posix"
            added_any=true
        fi
    done
    if [[ -d "$HOME/.config/fish" ]]; then
        add_path_block "$HOME/.config/fish/config.fish" "fish"
        added_any=true
    fi
    if [[ "$added_any" == false ]]; then
        add_path_block "$HOME/.profile" "posix"
    fi
    say "Restart your shell or source the updated shell configuration."
else
    say "Skipped shell PATH changes. Add this directory to PATH yourself:"
    say "  export PATH=\"$INSTALL_DIR:\$PATH\""
fi

say ""
say "The Pasqualina 1.1 Q5_K_M model downloads on first use (about 787 MB)."
if [[ ":$PATH:" == *":$INSTALL_DIR:"* ]]; then
    say "Run: pasqualina-tools edit \"I has a error.\""
else
    say "Run with $INSTALL_DIR/$bin_name, or open a new shell first."
fi
