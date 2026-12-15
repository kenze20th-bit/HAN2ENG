#!/bin/bash
# LaunchAgent 설치/제거 스크립트
set -e
cd "$(dirname "$0")/.."

PLIST_SRC="agent/com.han2eng.toggle.plist"
PLIST_DST="$HOME/Library/LaunchAgents/com.han2eng.toggle.plist"
BINARY="build/한영전환기.app/Contents/MacOS/haneng-toggle"

case "${1:-install}" in
  install)
    echo "📦 LaunchAgent 설치 중..."
    if [ ! -x "$BINARY" ]; then
      echo "❌ 앱이 없습니다. 먼저 ./build.sh 를 실행하세요."
      exit 1
    fi
    mkdir -p "$HOME/Library/LaunchAgents"
    sed "s|__PROJECT_DIR__|$PWD|g" "$PLIST_SRC" > "$PLIST_DST"
    launchctl bootout gui/$(id -u) "$PLIST_DST" 2>/dev/null || true
    launchctl bootstrap gui/$(id -u) "$PLIST_DST"
    echo "✅ 설치 완료. 로그인 시 자동으로 실행됩니다."
    echo "   로그: /tmp/haneng-toggle.log"
    ;;
  uninstall)
    echo "🗑️  LaunchAgent 제거 중..."
    launchctl bootout gui/$(id -u) "$PLIST_DST" 2>/dev/null || true
    rm -f "$PLIST_DST"
    echo "✅ 제거 완료"
    ;;
  *)
    echo "사용법: $0 [install|uninstall]"
    ;;
esac
