#!/bin/bash
# M3에서: 맥미니에 놓을 것을 build/macmini/ 에 만든다 (소스 없이 도는 실행 파일 + 자료를 뺀 화면)
#   bin/home-scoring                  pipeline/cli.ts — 단계 전부
#   bin/{verify_identity,naver_proxy}/  파이썬 두 개 (curl_cffi 포함)
#   web/                              vite 빌드. public/의 자료는 맥미니가 배포할 때 합친다 (sync.ts)
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.bun/bin:$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
OUT=build/macmini
rm -rf "$OUT"; mkdir -p "$OUT/bin"
bun install --frozen-lockfile

web() { bunx tsc -b && HOME_SCORING_SHELL=1 bunx vite build --outDir "$OUT/web" --emptyOutDir; }
cli() { bun build --compile pipeline/cli.ts --outfile "$OUT/bin/home-scoring"; }
py() {
  [[ -x build/venv/bin/pyinstaller ]] || { uv venv -q --python 3.13 --clear build/venv; uv pip install -q --python build/venv/bin/python -r pipeline/requirements.txt; }
  for n in verify_identity naver_proxy; do
    build/venv/bin/pyinstaller --noconfirm --log-level ERROR --onedir --collect-all curl_cffi --name "$n" \
      --distpath "$OUT/bin" --workpath build/pyi --specpath build/pyi "$PWD/pipeline/$n.py"
  done
}
web & a=$!; cli & b=$!; py & c=$!
wait $a; wait $b; wait $c
ls "$OUT/bin" "$OUT/web"
