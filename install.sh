#!/bin/bash
# AutoCoder 화면보호기 빌드 및 설치
#   ./install.sh            빌드해서 설치하고 시스템 설정을 연다
#   ./install.sh preview    설치하지 않고 창으로 미리 본다
#   ./install.sh build      빌드만 한다
#   ./install.sh auto       설치하고, 새 버전이 나오면 자동으로 설치되게 한다
#   ./install.sh auto-off   자동 업데이트를 끈다
#   ./install.sh uninstall  제거한다
set -euo pipefail
cd "$(dirname "$0")"

mode="${1:-install}"
target_dir="$HOME/Library/Screen Savers"
installed="$target_dir/AutoCoder.saver"
bundle="build/AutoCoder.saver"
label="local.autocoder.update"
agent="$HOME/Library/LaunchAgents/$label.plist"
log="$HOME/Library/Logs/AutoCoder.log"

auto_off() {
    launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
    rm -f "$agent"
}

# 로그인할 때와 1시간마다 update.sh 를 실행하도록 macOS 에 등록한다.
auto_on() {
    local script
    script="$(pwd)/update.sh"
    script="${script//&/&amp;}"
    script="${script//</&lt;}"
    auto_off
    mkdir -p "$(dirname "$agent")" "$(dirname "$log")"
    cat > "$agent" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key><string>$label</string>
    <key>ProgramArguments</key><array><string>/bin/bash</string><string>$script</string></array>
    <key>RunAtLoad</key><true/>
    <key>StartInterval</key><integer>3600</integer>
    <key>StandardOutPath</key><string>$log</string>
    <key>StandardErrorPath</key><string>$log</string>
</dict>
</plist>
PLIST
    launchctl bootstrap "gui/$(id -u)" "$agent"
    echo "자동 업데이트를 켰습니다. 1시간마다 확인합니다. 기록: $log"
}

case "$mode" in install|update|preview|build|auto|auto-off|uninstall) ;; *)
    echo "사용법: ./install.sh [preview|build|auto|auto-off|uninstall]" >&2; exit 2 ;;
esac

if [[ "$(uname)" != Darwin ]]; then
    echo "이 스크립트는 맥에서 실행해야 합니다." >&2; exit 1
fi

if [[ "$mode" == auto-off ]]; then
    auto_off
    echo "자동 업데이트를 껐습니다."
    exit 0
fi

if [[ "$mode" == uninstall ]]; then
    auto_off
    rm -rf "$installed"
    echo "제거했습니다."
    exit 0
fi

if ! xcode-select -p >/dev/null 2>&1; then
    echo "Apple 개발 도구가 필요합니다. 먼저 다음을 실행해 주세요: xcode-select --install" >&2
    exit 1
fi

swift_flags=(-O -swift-version 5 -target "$(uname -m)-apple-macos12.0" -framework AppKit -framework ScreenSaver)
sources=(Sources/AutoCoderCore/*.swift Sources/AutoCoderCore/Scenes/*.swift Sources/Mac/*.swift)
mkdir -p build

if [[ "$mode" == preview || "$mode" == build ]]; then
    echo "미리보기 앱 빌드 중..."
    xcrun swiftc "${swift_flags[@]}" -module-name AutoCoderPreview \
        "${sources[@]}" Sources/Preview/main.swift -o build/AutoCoderPreview
fi
if [[ "$mode" == preview ]]; then
    exec build/AutoCoderPreview
fi

echo "화면보호기 빌드 중..."
rm -rf "$bundle"
mkdir -p "$bundle/Contents/MacOS"
cp Info.plist "$bundle/Contents/Info.plist"
commit="$(git log -1 --format='%h (%cd)' --date=format:'%m-%d %H:%M' 2>/dev/null || echo unknown)"
/usr/libexec/PlistBuddy -c "Add :AutoCoderCommit string $commit" "$bundle/Contents/Info.plist"
xcrun swiftc "${swift_flags[@]}" -module-name AutoCoder -parse-as-library \
    -emit-library -Xlinker -bundle "${sources[@]}" -o "$bundle/Contents/MacOS/AutoCoder"
codesign --force --sign - "$bundle"

if [[ "$mode" == install || "$mode" == update || "$mode" == auto ]]; then
    mkdir -p "$target_dir"
    rm -rf "$installed"
    cp -R "$bundle" "$installed"
    # 이전 버전을 붙잡고 있는 프로세스를 정리해야 새 버전이 보인다.
    killall legacyScreenSaver 2>/dev/null || true
    git rev-parse HEAD > build/installed 2>/dev/null || true
    echo "설치했습니다. 시스템 설정의 화면보호기 목록에서 AutoCoder 를 선택하세요."
    if [[ "$mode" == install ]]; then
        open "x-apple.systempreferences:com.apple.ScreenSaver-Settings.extension" || true
    fi
    if [[ "$mode" == auto ]]; then
        auto_on
    fi
fi
