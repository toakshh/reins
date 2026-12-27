#!/bin/sh
# Installs Reins on Linux or a Mac for the person who runs it. No administrator rights are needed.
#
#   curl -fsSL https://raw.githubusercontent.com/toakshh/reins/main/install.sh | sh
#
# Optional, set before running it:
#   REINS_INSTALL_DIR   another folder than ~/.local/share/reins, or ~/Library/Application Support/Reins on a Mac
#   REINS_PACKAGE       a reins-....tar.gz that is already on this computer
#   REINS_PORTABLE      1 leaves the PATH, the menu of apps and everything else outside that folder alone

set -eu

say() { printf '%s\n' "$*"; }
fail() { printf '%s\n' "$*" >&2; exit 1; }
has() { command -v "$1" >/dev/null 2>&1; }

get() {
  # A connection can fail for a moment. The third failure is reported as it is.
  try=1
  while :; do
    if has curl; then curl -fsSL --connect-timeout 20 -o "$2" "$1" && return 0
    elif has wget; then wget -q -t 1 -T 20 -O "$2" "$1" && return 0
    else fail 'Reins needs curl or wget to download itself.'; fi
    [ "$try" -lt 3 ] || fail "Could not download $1"
    sleep $((2 * try))
    try=$((try + 1))
  done
}

# For the big file: shows how far it is, and goes on where it stopped, because a line can be slow or break off.
get_package() {
  still=0
  while :; do
    had=$(size_of "$2")
    code=0
    if ! has curl; then wget -q -c -t 1 -T 60 -O "$2" "$1" || code=1
    elif [ -t 2 ]; then curl -fL --progress-bar --connect-timeout 20 --speed-limit 1 --speed-time 60 -C - -o "$2" "$1" || code=$?
    else curl -fsSL --connect-timeout 20 --speed-limit 1 --speed-time 60 -C - -o "$2" "$1" || code=$?; fi
    [ "$code" != 0 ] || return 0
    # The server cannot go on from here.
    case $code in 22 | 33 | 36) rm -f "$2" ;; esac
    if [ "$(size_of "$2")" -gt "$had" ]; then still=0; else still=$((still + 1)); fi
    if [ "$still" = 4 ]; then
      [ "$(size_of "$2")" = 0 ] || fail 'The download broke off. Run the same command again, and it goes on where it stopped.'
      fail "Could not download $1"
    fi
    say 'The connection broke off. Going on...'
    sleep $((1 + still))
  done
}
size_of() { if [ -f "$1" ]; then wc -c <"$1" | tr -d ' '; else echo 0; fi; }

sum_of() { if has sha256sum; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d ' ' -f 1; }

# Puts our folder on the PATH of new terminals, in one line that uninstall.sh finds again.
add_to_path() {
  line='export PATH="$HOME/.local/bin:$PATH" # added by Reins'
  case ${SHELL##*/} in
    zsh) rc="${ZDOTDIR:-$HOME}/.zshrc" ;;
    fish) rc="${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d/reins.fish"; line='fish_add_path "$HOME/.local/bin" # added by Reins'; mkdir -p "$(dirname "$rc")" ;;
    bash)
      rc="$HOME/.bashrc"
      if [ "$os" = macos ]; then
        # Its windows read only the first of these, so a new one would hide the one the person has.
        for rc in "$HOME/.bash_profile" "$HOME/.bash_login" "$HOME/.profile" "$HOME/.bash_profile"; do [ ! -e "$rc" ] || break; done
      fi ;;
    *) rc="$HOME/.profile" ;;
  esac
  if ! grep -qs '# added by Reins$' "$rc"; then
    # A file without an end of line would swallow ours.
    if [ -s "$rc" ] && [ -n "$(tail -c 1 "$rc")" ]; then echo >>"$rc"; fi
    printf '%s\n' "$line" >>"$rc"
  fi
}

main() {
  download=https://github.com/toakshh/reins/releases/latest/download
  # The version a Mac gets while the newest release has no packages for it yet.
  mac=0.2.1
  portable=${REINS_PORTABLE:-0}
  [ "$(id -u)" != 0 ] || [ "${REINS_AS_ROOT:-0}" = 1 ] || fail 'Install Reins as yourself, without sudo. It needs no administrator rights.'

  case $(uname -s) in
    Linux) os=linux; dir="${XDG_DATA_HOME:-$HOME/.local/share}/reins" ;;
    Darwin) os=macos; dir="$HOME/Library/Application Support/Reins" ;;
    *) fail "Reins runs on Windows, Mac and Linux, not on $(uname -s)." ;;
  esac
  case $(uname -m) in
    x86_64 | amd64) arch=x64 ;;
    arm64 | aarch64) arch=arm64 ;;
    *) fail "Reins needs a 64-bit Intel, AMD or ARM processor. This one is $(uname -m)." ;;
  esac
  if [ "$os" = macos ]; then
    # Rosetta pretends to be an Intel Mac.
    if [ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" = 1 ]; then arch=arm64; fi
    old=$(sw_vers -productVersion | awk -F. '{ print ($1 < 13 || ($1 == 13 && $2 < 5)) }')
    [ "$old" = 0 ] || fail 'Reins needs macOS 13.5 or newer.'
  elif ls /lib/ld-musl-* >/dev/null 2>&1 && ! ls /lib*/ld-linux-* /lib/*/ld-linux-* >/dev/null 2>&1; then
    fail 'Reins needs a Linux with glibc, such as Ubuntu, Debian, Fedora or Arch. This one uses musl.'
  fi
  dir=${REINS_INSTALL_DIR:-$dir}
  package="reins-$os-$arch.tar.gz"

  temp=$(mktemp -d "${TMPDIR:-/tmp}/reins-XXXXXX")
  trap 'rm -rf "$temp"' EXIT
  trap 'exit 130' INT TERM

  # The package, checked against the sum that was published with it.
  if [ -n "${REINS_PACKAGE:-}" ]; then cp "$REINS_PACKAGE" "$temp/reins.tar.gz"
  else
    if [ "$os" = macos ] && [ "$(curl -sSL -o /dev/null -w '%{http_code}' --connect-timeout 20 "$download/$package.sha256" 2>/dev/null || true)" = 404 ]; then
      say "The newest version is not out for the Mac yet, so this installs Reins $mac."
      download="https://github.com/toakshh/reins/releases/download/v$mac"
    fi
    get "$download/$package.sha256" "$temp/sum"
    want=$(cut -d ' ' -f 1 "$temp/sum")
    [ "${#want}" = 64 ] || fail 'The download is damaged. Please try again.'
    # What has arrived is kept under the sum of the whole, so that it is only ever continued with the same file.
    mkdir -p "$dir"
    part="$dir/download-$(printf '%.16s' "$want").part"
    for f in "$dir"/download-*.part; do [ "$f" = "$part" ] || rm -f "$f"; done
    if [ -f "$part" ]; then say "Going on with the download of Reins, $(($(size_of "$part") / 1048576)) of about 60 MB are here..."
    else say 'Downloading Reins (about 60 MB)...'; fi
    if [ ! -f "$part" ] || [ "$(sum_of "$part")" != "$want" ]; then get_package "$download/$package" "$part"; fi
    [ "$(sum_of "$part")" = "$want" ] || { rm -f "$part"; fail 'The download is damaged. Please try again.'; }
    mv "$part" "$temp/reins.tar.gz"
  fi
  say 'Unpacking...'
  new="$temp/new"
  mkdir "$new"
  tar -xzf "$temp/reins.tar.gz" -C "$new"
  version=$(cat "$new/version.txt" 2>/dev/null || true)
  case $version in [0-9]*.[0-9]*.[0-9]*) ;; *) fail 'This is not a Reins package.' ;; esac
  "$new/runtime/node" --version >/dev/null 2>&1 || fail "Reins cannot run on this computer: $("$new/runtime/node" --version 2>&1 | head -n 2)"

  # Anthropic's Agent SDK comes straight from its maker, under the maker's terms. Only work with an API key needs it.
  if why=$("$new/runtime/node" "$new/app/bin/get-sdk.mjs" "$temp/sdk.tgz" 2>&1); then
    mkdir -p "$new/app/node_modules/@anthropic-ai/claude-agent-sdk"
    tar -xzf "$temp/sdk.tgz" -C "$new/app/node_modules/@anthropic-ai/claude-agent-sdk" --strip-components=1
  else say "Note: the Claude Agent SDK could not be added ($why). Everything except work with an Anthropic API key runs without it."; fi

  # Every version gets a folder of its own, so one that is still running is never touched.
  name="$version-$(date +%Y%m%d%H%M%S)"
  last=$(cat "$dir/current.txt" 2>/dev/null || true)
  mkdir -p "$dir/versions/$name"
  cp -R "$new/app" "$new/runtime" "$dir/versions/$name/"
  for f in reins reins-app uninstall.sh icon.png; do
    # A program that is running keeps its old file, because the new one takes the name and not the place.
    if [ -e "$new/$f" ]; then cp -p "$new/$f" "$dir/$f.new"; mv -f "$dir/$f.new" "$dir/$f"; fi
  done
  if [ -d "$new/Reins.app" ]; then rm -rf "$dir/Reins.app"; cp -Rp "$new/Reins.app" "$dir/Reins.app"; fi
  printf '%s' "$name" >"$dir/current.txt.new"
  mv -f "$dir/current.txt.new" "$dir/current.txt"
  # Older versions go, except the last one.
  for v in "$dir"/versions/*; do
    case ${v##*/} in "$name" | "$last") ;; *) rm -rf "$v" ;; esac
  done

  # The first start prepares the program for all later ones.
  "$dir/reins" version >/dev/null || fail "Reins was installed in $dir, but does not start."

  new_terminal=''
  if [ "$portable" != 1 ]; then
    mkdir -p "$HOME/.local/bin"
    ln -sf "$dir/reins" "$HOME/.local/bin/reins"
    case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) add_to_path; new_terminal=1 ;; esac
    if [ "$os" = macos ]; then
      mkdir -p "$HOME/Applications"
      rm -rf "$HOME/Applications/Reins.app"
      cp -Rp "$dir/Reins.app" "$HOME/Applications/Reins.app"
    else
      menu="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
      mkdir -p "$menu"
      cat >"$menu/reins.desktop" <<END
[Desktop Entry]
Type=Application
Name=Reins
Comment=One place to talk to all your AI agents
Exec="$dir/reins" gui
Icon=$dir/icon.png
Terminal=false
Categories=Development;Utility;
Keywords=AI;agent;assistant;
StartupWMClass=reins-app
END
      if has update-desktop-database; then update-desktop-database -q "$menu" 2>/dev/null || true; fi
    fi
  fi

  say ''
  say "Reins $version is installed."
  say '  reins                 talk to it in this terminal'
  if [ "$os" = macos ]; then say '  reins gui             open the window (also in the Applications folder of your home)'
  else say '  reins gui             open the window (also in the menu of your apps)'; fi
  say '  reins connect phone   control it from your phone'
  say '  reins connect claude  give work to your Claude app'
  if [ "$os" = linux ] && has ldd && ldd "$dir/reins-app" 2>/dev/null | grep -q 'not found'; then
    say ''
    say 'The window needs WebKitGTK, which is missing here. Until it is installed, "reins gui" uses your browser.'
    say '  Debian, Ubuntu   sudo apt install libwebkit2gtk-4.1-0'
    say '  Fedora           sudo dnf install webkit2gtk4.1'
    say '  Arch             sudo pacman -S webkit2gtk-4.1'
  fi
  if [ -n "$new_terminal" ]; then
    say ''
    say 'Open a new terminal first, so that it knows the command. Or run this in here:'
    say '  export PATH="$HOME/.local/bin:$PATH"'
  fi
}

# Everything is in a function, so that a download that breaks off halfway does nothing.
main "$@"
