#!/bin/bash
# 맥미니에서: M3에서 묶은 실행 파일과 화면(build-macmini.sh)을 가져와 바꿔 끼운다. data/·public/·.env는 건드리지 않는다.
# 다음 예약 작업부터 새 것이 돌고, 네이버 프록시만 바로 다시 띄운다. 배포(gh-pages)는 다음 sync 때 된다.
set -euo pipefail
D="$HOME/Library/Application Support/home-scoring"
if launchctl list | awk '$3 ~ /^com\.home-scoring\.(daily|commute|molit)/ && $1 != "-"' | grep -q .; then echo "예약 작업이 도는 중이라 그만둠" >&2; exit 1; fi
ssh m3max 'bash ~/GitHub/home-scoring/scripts/build-macmini.sh' >/dev/null
rm -rf "$D/new"; mkdir -p "$D/new"
rsync -a m3max:GitHub/home-scoring/build/macmini/ m3max:GitHub/home-scoring/scripts/deploy-macmini.sh "$D/new/"
# 서명 신원이 같으면 다시 묶어도 macOS 권한(iCloud Drive 접근)이 유지된다
codesign -f -s "Apple Development: geeksbaek@gmail.com (F73X5NNKAX)" -i com.jongyeol.home-scoring "$D/new/bin/home-scoring" 2>/dev/null
"$D/new/bin/home-scoring" --help >/dev/null 2>&1 || [[ $? == 2 ]]
mv "$D/new/deploy-macmini.sh" "$D/deploy.sh"
for x in bin web; do rm -rf "$D/$x.prev"; if [[ -d "$D/$x" ]]; then mv "$D/$x" "$D/$x.prev"; fi; mv "$D/new/$x" "$D/$x"; done
rmdir "$D/new"
launchctl kickstart -k "gui/$(id -u)/com.home-scoring.naver-proxy"
sleep 3; curl -fsS http://127.0.0.1:8787/health; echo
