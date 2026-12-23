#!/bin/bash
# 새 버전이 있으면 받아서 다시 설치한다. ./install.sh auto 로 켜면 macOS 가 주기적으로 실행한다.
set -euo pipefail
cd "$(dirname "$0")"

say() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*"; }
notify() { command -v osascript >/dev/null && osascript -e "display notification \"$1\" with title \"AutoCoder\"" || true; }

# 화면보호기가 켜져 있는 동안에는 건드리지 않고 다음 차례로 미룬다.
if pgrep -x ScreenSaverEngine >/dev/null 2>&1; then exit 0; fi

# 따라갈 원격 브랜치가 없으면 할 일이 없다.
git rev-parse --abbrev-ref '@{upstream}' >/dev/null 2>&1 || exit 0
git fetch --quiet || { say "연결 실패. 다음에 다시 시도합니다."; exit 0; }
git merge --ff-only --quiet '@{upstream}' || { say "이 폴더에 직접 고친 내용이 있어 업데이트를 건너뜁니다."; exit 1; }

head="$(git rev-parse HEAD)"
mkdir -p build
[[ "$(cat build/installed 2>/dev/null || true)" == "$head" ]] && exit 0

say "새 버전 설치: ${head:0:7}"
if ./install.sh update; then
    notify "새 버전을 설치했습니다."
else
    say "설치 실패. 이전 버전은 그대로 남아 있습니다."
    notify "업데이트 실패. 로그를 확인하세요."
    exit 1
fi
