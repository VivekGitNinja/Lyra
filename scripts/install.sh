#!/usr/bin/env bash
# Lyra macOS installer — the zero-warning install route.
#
# Downloads the latest Lyra release zip with curl (curl downloads do not
# carry the com.apple.quarantine flag that browsers add, so Gatekeeper
# does not block the app), installs it to /Applications, and opens it.
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/VivekGitNinja/Lyra/main/scripts/install.sh | bash
#   LYRA_VERSION=v3.0.1 bash install.sh   # pin a specific version
set -euo pipefail

REPO="VivekGitNinja/Lyra"
APP_NAME="Lyra.app"
INSTALL_DIR="/Applications"

say() { printf '%s\n' "$*"; }
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }

# --- Guards ---------------------------------------------------------------
if [ "$(uname -s)" != "Darwin" ]; then
  fail "Lyra's installer is for macOS only. For Windows, download Lyra-Windows.zip from https://github.com/${REPO}/releases/latest"
fi
command -v curl >/dev/null 2>&1 || fail "curl is required but was not found."
command -v unzip >/dev/null 2>&1 || command -v ditto >/dev/null 2>&1 || fail "unzip (or ditto) is required but was not found."

# --- Resolve download URL ---------------------------------------------------
if [ -n "${LYRA_VERSION:-}" ]; then
  VERSION="${LYRA_VERSION}"
  case "$VERSION" in
    v*) ;;
    *) VERSION="v${VERSION}" ;;
  esac
  ZIP_URL="https://github.com/${REPO}/releases/download/${VERSION}/Lyra-macOS.zip"
  say "Installing Lyra ${VERSION}..."
else
  ZIP_URL="https://github.com/${REPO}/releases/latest/download/Lyra-macOS.zip"
  say "Installing the latest Lyra..."
fi

TMPDIR_WORK="$(mktemp -d "${TMPDIR:-/tmp}/lyra-install.XXXXXX")"
trap 'rm -rf "$TMPDIR_WORK"' EXIT
ZIP_PATH="${TMPDIR_WORK}/Lyra-macOS.zip"

say "Downloading ${ZIP_URL}"
curl -fsSL --retry 3 -o "$ZIP_PATH" "$ZIP_URL" || fail "Download failed. Check your connection and try again, or grab the DMG from https://github.com/${REPO}/releases/latest"

say "Unpacking..."
if command -v unzip >/dev/null 2>&1; then
  unzip -q "$ZIP_PATH" -d "$TMPDIR_WORK"
else
  ditto -x -k "$ZIP_PATH" "$TMPDIR_WORK"
fi

[ -d "${TMPDIR_WORK}/${APP_NAME}" ] || fail "Downloaded archive did not contain ${APP_NAME}."

# --- Install ----------------------------------------------------------------
if [ -d "${INSTALL_DIR}/${APP_NAME}" ]; then
  say "Replacing existing ${INSTALL_DIR}/${APP_NAME}..."
  rm -rf "${INSTALL_DIR}/${APP_NAME}" 2>/dev/null || sudo rm -rf "${INSTALL_DIR}/${APP_NAME}"
fi

if ! cp -R "${TMPDIR_WORK}/${APP_NAME}" "${INSTALL_DIR}/" 2>/dev/null; then
  say "Administrator permission is needed to write to ${INSTALL_DIR}."
  sudo cp -R "${TMPDIR_WORK}/${APP_NAME}" "${INSTALL_DIR}/"
fi

# Belt and braces: curl downloads normally carry no quarantine flag,
# but clear it if present so first launch is warning-free.
xattr -dr com.apple.quarantine "${INSTALL_DIR}/${APP_NAME}" 2>/dev/null || true

# --- Verify + open ------------------------------------------------------------
if command -v codesign >/dev/null 2>&1; then
  if codesign --verify --deep --strict "${INSTALL_DIR}/${APP_NAME}" 2>/dev/null; then
    say "Code signature verified."
  else
    say "Note: code-signature check did not pass (expected for ad-hoc signed builds); continuing."
  fi
fi

say "Lyra installed to ${INSTALL_DIR}/${APP_NAME}"
say "Opening Lyra..."
open "${INSTALL_DIR}/${APP_NAME}" || true
say "Done. Lyra lives in your menu bar — press Control+Command+N for night mode."
