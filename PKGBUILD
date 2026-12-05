# Maintainer: TeamFinder
pkgname=teamfinder
pkgver=0.2.0
pkgrel=1
pkgdesc='TeamFinder — поиск участников в команды и совместные проекты'
arch=('x86_64' 'aarch64')
url='https://teamfinder.64-188-96-25.sslip.io'
license=('custom')
depends=('gtk3')
makedepends=('clang' 'cmake' 'ninja' 'pkgconf')
options=('!strip' '!debug' '!lto' '!buildflags')

_find_flutter() {
  if command -v flutter >/dev/null 2>&1; then
    command -v flutter
    return 0
  fi
  local candidate
  for candidate in \
    /opt/flutter/bin/flutter \
    "$HOME/develop/flutter/bin/flutter" \
    "$HOME/flutter/bin/flutter"; do
    if [[ -x "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  echo "Flutter SDK not found. Install flutter (e.g. yay -S flutter-bin) or add flutter/bin to PATH." >&2
  return 1
}

prepare() {
  rm -rf "$srcdir/app"
  mkdir -p "$srcdir/app"
  tar -C "$startdir/app" --exclude='./build' --exclude='./.dart_tool' -cf - . | tar -C "$srcdir/app" -xf -
}

build() {
  local flutter_bin
  flutter_bin="$(_find_flutter)"
  local api_url="${API_BASE_URL:-https://teamfinder.64-188-96-25.sslip.io}"

  cd "$srcdir/app"
  "$flutter_bin" pub get
  "$flutter_bin" build linux --release --dart-define="API_BASE_URL=$api_url"
}

package() {
  local flutter_arch='x64'
  if [[ "$CARCH" == 'aarch64' ]]; then
    flutter_arch='arm64'
  fi
  local bundle="$srcdir/app/build/linux/$flutter_arch/release/bundle"

  install -d "$pkgdir/opt/teamfinder" "$pkgdir/usr/bin"
  cp -a "$bundle/." "$pkgdir/opt/teamfinder/"
  ln -s /opt/teamfinder/teamfinder "$pkgdir/usr/bin/teamfinder"

  install -Dm644 "$srcdir/app/linux/packaging/io.teamfinder.app.desktop" \
    "$pkgdir/usr/share/applications/io.teamfinder.app.desktop"
  install -Dm644 "$srcdir/app/web/icons/Icon-512.png" \
    "$pkgdir/usr/share/icons/hicolor/512x512/apps/teamfinder.png"
  install -Dm644 "$srcdir/app/web/icons/Icon-192.png" \
    "$pkgdir/usr/share/icons/hicolor/192x192/apps/teamfinder.png"
}
