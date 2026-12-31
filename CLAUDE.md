# CLAUDE.md

## 작업 원칙

- **UI 변경은 반드시 직접 테스트**: Chrome DevTools MCP로 스크린샷/DOM 검사를 통해 정상 동작 확인. 문제가 있으면 자율적으로 수정. 사용자에게 테스트를 시키지 않는다.
- **데이터 수집 시 매 건 저장**: 프로세스 크래시 대비. 배치 저장 금지.
- **공휴일 데이터 제외**: 출퇴근 측정, 실거래 수집 모두 공휴일/주말 데이터 포함 금지.
- **외부 API 매칭은 좌표 검증 필수**: 이름 검색만으로 매칭하지 말 것. K-apt 주소 → 카카오 geocode → 후보 polygon 좌표 비교 (500m 이내 OK). hcode/place_id/kapt_code 모두 적용.
- **신규 데이터 수집 후 audit 실행**: `bun pipeline/audit_hcode.ts`로 mismatch 0 확인. daily.ts에 자동 포함됨.
- **프론트엔드 기능 개발 후 자동 커밋·배포**: `home-scoring/src/` 변경 작업이 끝나면 사용자 별도 지시 없이 다음 절차를 자동 수행한다. 작업 단위가 명확히 마무리된 시점(타입 체크 통과 + UI 검증 완료)에만 실행하고, 중간 산출물 상태에서는 금지.
  1. `home-scoring`에서 변경된 소스 파일만 선택적으로 add (전체 add는 hook으로 자동 차단됨 — `.claude/hooks/block-git-add-all.sh`).
  2. 변경 내용을 요약한 한국어 커밋 메시지로 main에 commit + push.
  3. 맥미니에서 `"$HOME/Library/Application Support/home-scoring/deploy.sh"` (M3에서 묶어 설치) → 같은 폴더에서 `bin/home-scoring sync` (최신 자료와 합쳐 `gh-pages`로 force push). **M3에서 바로 배포하지 않는다** — M3의 `data/`·`public/`은 옛 사본이라 옛 자료가 올라간다.
  4. 배포 결과 한 줄 보고 (커밋 해시, gh-pages 해시).

## 프로젝트 개요

서울특별시 25개 구 + 경기도(수원/성남/용인/하남/화성/안양/의왕/과천) 아파트 매매 실거래가를 수집·분석하는 대시보드.
- **런타임**: Bun + TypeScript
- **프론트엔드**: React + Vite + Tailwind + shadcn/ui (base-ui) → GitHub Pages 배포
- **대상**: 약 5,900개 단지, 16,000개 (단지×면적) — 실거래가 r3 (2026-02 이후) 보유 단지 전체
- **데이터 배포**: `data-seoul.json` + `data-gyeonggi.json` + `data-index.json` 도시별 분할 (합본 `data.json`은 100MB+로 폐기). 프론트엔드는 index 로드 후 shard 병합.

## 저장소 구조 (단일 repo)

과거 백엔드(`~/GitHub/home`)와 프론트엔드(`~/GitHub/home-scoring`)가 분리돼 있었으나 **`home-scoring` 단일 repo로 통합**됨.
- `pipeline/` — 데이터 파이프라인 (Bun/TS): `daily.ts`, `sync.ts`, `commute.ts`, `collect_*.ts` 등. 자료 폴더와 다른 단계 부르기는 `root.ts`, 맥미니 실행 파일의 입구는 `cli.ts`.
- `src/` — React+Vite 프론트엔드.
- `scripts/` — MOLIT 보도자료 수집(`collect_molit_press.ts`), 맥미니용 묶기(`build-macmini.sh`, M3에서)·설치(`deploy-macmini.sh`, 맥미니에서).
- `data/` — 파이프라인 입출력. **`data/*.json`은 .gitignore**(대용량, gh-pages로만 배포). `molit_press_releases.json`·`molit_press_attachments/`만 추적.
- `pipeline/sync.ts`가 스코어링 후 `public/` shard 작성 → `bun run build` → `dist/`를 `gh-pages` 브랜치로 force push.

**실행 위치 (2026-12-31~)**: 소스와 빌드는 M3(`ssh m3max`, `~/GitHub/home-scoring`), 예약 실행은 맥미니. 맥미니에는 소스 없이 `~/Library/Application Support/home-scoring/`에 `bin/home-scoring`(단계 전부), `bin/verify_identity/`·`bin/naver_proxy/`(파이썬 포함), `web/`(자료 뺀 화면), `data/`, `public/`, `.env`만 있다. 최신 자료는 맥미니에 있다. `sync`가 `web/` + `public/` → `dist/` → `gh-pages`. 손으로 돌릴 때: `bin/home-scoring <단계> [옵션]`, 배포 없이 보려면 `sync --no-push`.

## 같은 단지명 멀티 단지 분리

서울 추가로 동명단지가 폭증(현대 38개 동, 삼성 15개 동 등). `bun pipeline/split_dup_apts.ts --apply`로 단지명+법정동 ≥5건 단위로 `이름(법정동)` 형식 분리. 분리 후 bjd_code/hcode/building/kapt 등 재수집 필요.

## 스케줄 (launchd · `~/Library/LaunchAgents`)

| 시각 | 작업 | 비고 |
|------|------|------|
| 05:00 | MOLIT 보도자료 수집·변환 | `home-scoring molit_press --download-attachments --convert-md` (RSS 증분 + PDF → markdown via `codex` gpt-5.5 high → `public/molit_press.json`) |
| 06:30 | 출근 시간 측정 (일찍) | `home-scoring commute` |
| 07:30 | 일일 파이프라인 | `home-scoring daily` (공휴일 자동 스킵) |
| 08:00 | 출근 시간 측정 (늦게) | `home-scoring commute` |
| 16:00 | 퇴근 시간 측정 (일찍) | `home-scoring commute --reverse` |
| 18:00 | 퇴근 시간 측정 (늦게) | `home-scoring commute --reverse` |

**launchd 운영**:
- plist: `~/Library/LaunchAgents/com.home-scoring.{molit-press,commute-morning,commute-morning2,daily,commute-evening,commute-evening2}.plist`
- 모두 `WorkingDirectory = ~/Library/Application Support/home-scoring`, 실행 파일은 그 안의 `bin/home-scoring <단계>`.
- 로그: `~/Library/Logs/home-scoring/{label}.log` / `.err`
- plist 수정 후 `launchctl unload <plist> && launchctl load <plist>`로 reload.
- **wall-clock 스케줄 한계**: 지정 시각에 맥이 sleep이면 그날 미실행 → 깨어날 때 1회만 catch-up. 정시 실행 보장 안 됨.

## 일일 파이프라인 (`daily.ts`)

1. `collect.ts` — 실거래가 증분 수집 (마지막 거래월 - 2개월부터 백필). 거래 수가 2% 넘게 줄면 파이프라인 중단(CSV 손상 가드)
2. `identity.ts` — apt_identity.json 동기화 (data.json 기반, 신규 단지 자동 추가)
3. `verify_identity.py` truth→hcode→naver→kapt→apply — 신규 단지 식별자 지번 검증 + 오매칭 파생 데이터 무효화
4. coords/slope/schools — 누락 보강
5. `sync.ts` — 스코어링 + 배포

**주의**: 신규 단지(r3 첫 진입)는 `sync` 후 `data.json`에 등장 → identity는 다음 사이클에 추가됨. 즉시 식별자 매핑 필요 시 sync 후 identity 한 번 더 실행.

## 핵심 지침

### 식별자 검증 — 실거래 지번이 ground truth (`pipeline/verify_identity.py`)

- **ground truth = 실거래 신고의 (시군구, 법정동, 지번)**. 카카오 지번 geocode로 좌표+법정동코드 획득(`_verify_truth.json`).
- **K-apt 주소를 truth로 쓰지 말 것**: 마을 단지(이매촌·무지개·까치마을·한솔마을 등)에서 K-apt가 대표 단지 하나로 묶여
  (이매촌 8개 단지 → 이매촌청구) 그 주소를 truth 삼은 hcode·네이버 단지·건축물대장·KB·출퇴근 출발지가 줄줄이 옆 단지로 오염됐었음.
- **500m 거리 검증 금지**: 인접 단지는 200m 안이라 못 거름. 대신
  - hcode: 호갱노노 검색 결과 `address`의 (법정동, 지번) 정확 일치 → 없으면 단지 polygon이 truth 좌표 포함(≤30m)
  - 네이버: `fin.land.naver.com/front-api/v1/complex?complexNumber=N`의 (legalDivisionNumber, jibun) 정확 일치 →
    후보는 `m.land.naver.com/complex/ajax/complexListByCortarNo?cortarNo=법정동코드`. 없으면 검증된 hcode polygon 안 단지
  - K-apt: `kapt_info.addr`의 (법정동, 지번) 불일치면 해제(→ 건축물대장 fallback), 파생 데이터(building/unit_types/관리비 등) 무효화
  - KB: `bubcode`+`arno` 정확 일치, 아니면 KB 좌표가 검증된 hcode polygon 안일 때만 유지
  - 마지막 수단 `name+dist`: 정규화 이름 완전 일치 + truth 500m 이내 후보가 유일할 때만 (예: 네이버가 파크타운 4개 단지를 1개로 묶은 경우)
- 결과 `_verify_{hcode,naver,kapt}.json`(status: ok/fixed/ok_poly/fixed_name/unresolved…), API 캐시 `data/_vi_cache/`. 재실행 시 신규 단지만 처리, `--redo`로 unresolved 재시도.

### hcode 매칭 — 좌표 검증 필수

호갱노노 검색 API는 동명이인이 많고 지역 필터링이 부정확함.
- **단순 이름 검색 → 거리 검증 없이 매칭 절대 금지** (과거 22% 오매칭 사례)
- 매칭 절차:
  1. K-apt 도로명/지번 주소 → 카카오 geocode (ground truth 좌표)
  2. 호갱노노 검색 → 후보별 polygon 좌표 조회
  3. ground truth와 500m 이내 거리만 매칭
- 잘못된 hcode가 들어가면 dong_coords/slope/school_map이 모두 오염됨

### 실거래가 수집 — 신고 지연 백필 필수

부동산 거래 신고는 30일 이내 가능 → 지연 신고건이 사후 등록됨.
- `collect.ts` 증분수집은 **마지막 거래월 - 2개월부터** 재조회 (단순 lastMonth부터 ❌)
- 5월 진입 후에도 4월 거래가 새로 등록될 수 있음 → 백필 안 하면 누락
- `deduplicate`로 중복 자동 제거되므로 안전

### 세대수 — 건축물대장 전유부 API 우선

환금성 = 해당 타입 거래건수 / 해당 타입 세대수.
- **세대수는 건축물대장 전유부 API (`getBrExposPubuseAreaInfo`) 우선**. K-apt 범위 데이터(kaptMparea60/85/135) 사용 금지.
- K-apt는 60~85㎡를 하나로 묶어 우리 타입 분류(59/74/84)와 불일치.
- `collect_unit_types.ts`: K-apt 미등록 단지(`kapt_code` 없음, bjd_code+jibun으로 조회)도 정밀 수집.
  - `exposPubuseGbCd === "1"` (전유) + `mainPurpsCdNm` "아파트" 필터
  - 호별 area aggregate, area별 세대수
  - **같은 부지(jibun)에 단지 여럿 있으면 bldNm 정확 매칭만 허용 (fallback 금지)** — 까치마을(1단지)/(4단지) 같은 케이스 오매핑 회피
- `unit_types.ts` (구버전): K-apt 4분류 fallback, `fromKapt: true` 표시.

### 같은 단지명 멀티 단지 — 법정동 suffix로 분리

- **부동산 실거래가 데이터의 단지명은 법정동 단위로 중복 가능**: 예) "광교호반베르디움"이 이의동(555세대)과 원천동(1330세대)에 따로 존재. "현대" 같은 generic 이름은 11개 동에 산재.
- **분리 정책**: 같은 단지명 + 법정동 ≥2 + 각 5+ 거래 → `{name}({법정동})` 형식으로 분리.
- 거래 CSV의 단지명, identity entry, 모든 데이터 파일 key (kapt_info/hcode/building_info/unit_types/coords/slope/schools/소아과/mgmt 등) 일괄 갱신.
- 분리된 entry는 hcode/kapt_code/지번 등을 새로 검색 (호갱노노 좌표 검증, kakao geocode).
- 약 37개 단지명이 분리 대상, 총 63개 신규 entry 생성됨.

### 면적/atype 표시 정책

- **atype 버킷 분류는 raw 면적 그대로 비교** (`Math.round()` 금지). 84.99 → atype "84" (반올림 시 "99"로 잘못 분류됨).
- **84타입 경계 86㎡까지**: 부동산 표기상 84.x ~ 85.x는 모두 25평형(84타입). 85.00은 "99"가 아닌 "84"로 그룹화 (`a >= 86`이 "99"). 영흥숲푸르지오파크비엔 등 84.98/84.99/85.00이 같은 평면의 변형인 케이스가 다수.
- `data.json`의 `area`는 소수점 2자리 (`Math.round(a*100)/100`).
- **Chip 표시는 `Math.floor(area)` 정수**: 한 row가 atype 버킷 단위 집계라 정밀 표시는 잘못된 인상 줌.

### 네이버부동산 평면형 번호 — 배열 + 하이픈

`articlePyeongTypeNumbers`는 단지 내 raw 면적 오름차순 1-based 인덱스. **여러 평면형 번호를 하이픈으로 구분** (`?articlePyeongTypeNumbers=6-7`).
- 한 atype 버킷(예: "84")에 여러 평면형(84.7/84.96/84.97 등)이 들어가므로 모두 매핑.
- 인덱스 source: `dfAllTyped` (직거래/1층 포함 전체 거래) + `unit_types.json` (건축물대장 전유부) 합집합. dfTyped 단독 사용 금지 (1층/직거래 누락).
- `pyeong_type_nos: number[] | null` (data.json), `naverLandUrl()`이 `.join("-")` 처리.

### 건축물대장 — 표제부 fallback

`getBrRecapTitleInfo` (총괄표제부)에 vlRat/bcRat가 없으면 `getBrTitleInfo` (표제부) 평균 사용.
- 오래된 단지나 분리된 단지는 총괄표제부 미등록 케이스 있음

### 주차 — 네이버부동산 최우선

- **세대당 주차대수 ground truth = 네이버부동산**. fin.land 단지 페이지 RSC에 `parkingInfo:{totalParkingCount, parkingCountPerHousehold}` 임베드. 올바른 단지별 세대수로 계산돼 과소집계·구축 저값 모두 정확(17개 단지 검증 전부 정답 일치). 2026-06 기준 5107/5158단지(99%) 수집, rows 82.7%가 네이버 출처.
  - `pipeline/collect_naver_parking.py`: **curl_cffi Chrome TLS 임퍼소네이트 필수**(네이티브 fetch는 403). 워밍업 후 `/complexes/{cno}` GET → RSC 정규식 추출. `data/naver_parking.json`(gitignore)에 매 건 저장·resume. complexNo는 `naver_complex_ids.json`.
  - 주차는 거의 안 변하므로 주기 갱신(주/월 단위)으로 충분.
- **fallback(네이버 없는 ~826 rows)**: 건축물대장 → K-apt. `building.parking > 0` 우선, 과소집계 교정(`bestParking`): 건축물대장이 세대당 1대 미만인데 K-apt가 현실범위(1.0~2.0)면 K-apt 채택, 멀티단지 분할 과대(>2.0)는 배제.
  - K-apt(`kaptdPcntu/kaptdPcnt`)·건축물대장 모두 분할단지에서 부정확 케이스 다수(신봉센트레빌1단지 K-apt 267 vs 실제 567 등).
- **세대당 1대 미만이 전부 오류는 아님**: 네이버 기준으로도 26%가 <1.0 — 대부분 2000년 이전 구축의 실제값.
- `sync.ts`: `parking_per_hh` 우선순위 네이버 > bestParking. `parking_src`(naver/building/kapt)로 출처 노출, 팝오버 표시.

### 관리비 — V2 API, 공용+개별 합산

- **공용관리비**: `AptCmnuseManageCostServiceV2` (인건비/경비/청소/수선/승강기/시설/세금/차량)
- **개별사용료**: `AptIndvdlzManageCostServiceV2` (난방/급탕/전기/수도/가스)
- 개별사용료 필드는 **문자열**로 반환됨 → `parseFloat` 필수 (`typeof v === "number"` 체크 금지)
- 단위: 원 (단지 전체) → 세대수로 나눠 만원/세대/월로 변환

### KB시세 — 빌드타임 매칭 + 런타임 실시간 조회 (하이브리드)

- **매칭은 빌드타임, 시세는 런타임**. `collect_kb_price.ts`가 좌표검증으로 단지를 매칭해 대표 `complexNo`+`면적일련번호`를 `kb_price.json`의 `cno`/`ano`로 저장 → `sync.ts`가 AptData `kb_cno`/`kb_ano`로 배포.
- 프론트 `src/lib/kbLivePrice.ts`: PricePopover 열 때 `BasePrcInfoNew` 1콜로 **당일 KB시세 라이브 조회**. 세션 캐시, 실패 시 정적 `kb_sale` fallback. 라벨 "(실시간)" vs "(자동)"으로 구분.
- **CORS**: api.kbland.kr은 요청 Origin을 그대로 반사 + 무인증. GET은 `Referer`/`Origin`/`webservice` 헤더 없이도 동작(브라우저 단순요청, preflight 없음).
- 매칭 모호성(동명단지)은 빌드타임 좌표검증 결과 재사용으로 회피 — 런타임은 검증된 cno/ano만 신뢰.

### 출퇴근 — 공휴일 제외

- 한국 공휴일 + 근로자의 날(5/1) 데이터 삭제
- `commute_results.json`에서 해당 날짜 배치 제거 후 sync
- **공휴일 판정 자동화** (`pipeline/holidays.ts`): 구글 공개 "대한민국의 휴일" 캘린더 ICS 피드 조회(키·활용신청 불필요). DESCRIPTION이 "공휴일"로 시작하는 VEVENT만 채택 → 임시공휴일(지방선거일 등)·대체공휴일 자동 반영. `data/holidays_cache.json`(gitignore)에 캐시, 네트워크 실패 시 하드코딩 `KR_HOLIDAYS` fallback. `daily.ts`·`commute.ts`가 진입점에서 `refreshHolidays()` 호출로 매 실행 갱신. `sync.ts` 출퇴근 집계도 `isNonBusinessDay` 가드(평일 공휴일이 요일 필터를 통과하던 문제 차단).

### 출퇴근 — 시간대 2종(일찍/늦게) + hour 기반 슬롯 분류

- **하루 4회 측정**: 출근 06:30(일찍)/08:00(늦게), 퇴근 16:00(일찍)/18:00(늦게). 4개 launchd job(commute-morning/morning2/evening/evening2)이 동일 `commute.ts`를 실행 — 슬롯 구분 인자 없이 **실행 시각(hour)으로 sync가 자동 분류**.
- **슬롯 분류는 측정 시각 hour 기반** (`sync.ts` `inSlotWindow`): 출근 early=hour 6–7 / late=8–9, 퇴근 early=15–16 / late=17–19. sleep 후 catch-up이 윈도우 밖 시각에 실행되면 자동 배제 → "06:30 출근" 버킷에 10시 측정값이 안 섞임. **슬롯 필드 없는 레거시 데이터(06시/16시)는 자동 early.**
- **배포 필드**: `morning`/`evening`(일찍) + `morning_late`/`evening_late`(늦게), 각 `_cnt`/`_details` 동반. 늦게 데이터 누적 전(첫 18:00 실행 전)까지는 null → 프론트는 graceful "-".
- **프론트 토글**: 필터바 "일찍(06:30/16:00) / 늦게(08:00/18:00)" Select(`commuteSlot`, localStorage `f_commuteSlot`). 선택 슬롯이 `commuteScore`·테이블 배지·팝오버·정렬·종합점수에 모두 반영(`commuteValues(d, slot)` 헬퍼). `scoring.ts` `commuteScore(d, slot)`.
- **길찾기 = 하이브리드(Kakao 기본 + 일부 네이버)** — 네이버 무료 월 6만 한도 안에 맞추기 위한 라우팅. `commute.ts` `driveTime(useNaver,…)` → `driveTimeKakao`/`driveTimeNaver`.
  - **네이버 호출 조건**(`useNaver`) = ① 지역 ∈ {수원시·용인시·화성시}(`NAVER_REGIONS`) AND ② 현재가(`r3_avg`, 없으면 `avg`) **아무 타입이나 ≤10억**(`NAVER_PRICE_MAX=100000`만원) AND ③ **늦은 슬롯 실행**(출근 hour 8–9 / 퇴근 hour 17–19, `isLateRun`). 셋 다 만족하는 단지만 네이버 → 약 **1,184단지**(`naverNames`).
  - **네이버 호출량**: 1,184 × 2슬롯(늦은) × ~22영업일 = **월 ~52,000건**(무료 6만의 0.87배, 약 13% 마진). 일 한도 6만도 여유.
  - **네이버 API**: NCP Maps Directions 5 `maps.apigw.ntruss.com/map-direction/v1/driving`, 헤더 `x-ncp-apigw-api-key-id`/`x-ncp-apigw-api-key`(`.env` `NAVER_CLIENT_ID`/`NAVER_CLIENT_SECRET`), 옵션 `traoptimal`. 응답 `route.traoptimal[0].summary.{distance(m),duration(**ms**)}` → `/1000/60` 분 환산. 429·5xx backoff. **현행 Maps(Application Service) 제품 무료 제공량 사용**(구 'AI NAVER API ▶ 지도' 2025-05-28 무료종료와 별개). **월/일 한도는 콘솔 '사용량 제한'으로 가드 권장**.
  - **카카오 길찾기**(나머지 전부): Kakao Mobility `apis-navi.kakaomobility.com/v1/directions`, `priority=RECOMMEND`, duration 초(`/60`). 일 ~22,500건 → 무료 10,000/일 × 3키 = 30,000/일 한도 내. quota(-10) backoff + 키 소진 시 `exhausted` 로테이션, 전 키 소진은 fatal(불완전 batch 저장 금지).
- **좌표(geocode)는 Kakao Local**: `kakaoJson(…, "local")`, `KAKAO_KEYS` 라운드로빈. 좌표 캐시(`commute_coords_cache.json`)로 매 실행 사실상 1회성. 키별 OPEN_MAP_AND_LOCAL 권한차(403)는 `localDisabled` 자동 우회.

## 데이터 커버리지 (2026-05-07 기준)

전체 1555개 단지 기준:

| 데이터 | 커버리지 | 비고 |
|--------|----------|------|
| 호갱노노 hcode | 1537/1555 (98.8%) | 좌표 검증 통과 |
| 좌표 | 1504/1555 (96.7%) | hcode polygon |
| 고저차 | 1504/1555 (96.7%) | Google Elevation |
| 배정초등학교 | 1504/1555 (96.7%) | 학구도안내서비스 |
| 건축물대장 세대수 | 1512/1555 (97.2%) | 건축물대장 표제부 |
| 용적률/건폐율 | 1418/1555 (91.2%) | 총괄표제부 + 표제부 fallback |
| K-apt 단지정보 | 1032/1555 (66.4%) | 150세대+ 의무관리만 등록 |
| 관리비 | 860/1555 (55.3%) | K-apt 등록 단지 중 보고분 |
| 회계감사 | 1032/1555 (66.4%) | |
| 유지관리이력 | 875/1555 (56.3%) | |
| 장기수선충당금 | 770/1555 (49.5%) | |
| 학폭 | 318/321 학교 (99%) | 4개년 완전 수집 |

### 미수집 단지 분류

- **K-apt 미등록 523개**: 150세대 미만 의무관리 미대상 (수집 불가)
- **호갱노노 미등록 18개**: 영문/숫자 단지명, 신축 단지 (수집 불가)
- **K-apt 등록되었으나 데이터 없음**: 단지가 보고하지 않은 케이스 (mgmt 169, maintenance 154 등)

## 파일 구조

### 핵심 스크립트
- `pipeline/daily.ts` — 일일 파이프라인 (수집→검증→스코어링→배포)
- `pipeline/identity.ts` — apt_identity.json 마스터 빌드 (data.json 기반)
- `pipeline/audit_hcode.ts` — hcode 좌표 검증 (mismatch 자동 검출)
- `pipeline/sync.ts` — 스코어링 + data.json + GitHub Pages 배포
- `pipeline/commute.ts` — 출퇴근 측정 (길찾기 하이브리드: Kakao Mobility 기본 + 수원/용인/화성 ≤10억·늦은슬롯만 네이버 NCP, geocode는 Kakao Local)
- `pipeline/collect.ts` — 실거래가 증분 수집

### 데이터 수집
- `pipeline/collect_hcode.ts` — 호갱노노 hcode (좌표 검증 포함)
- `pipeline/collect_coords.ts` — 동별 좌표 (hcode polygon)
- `pipeline/collect_slope.ts` — 고저차 (Google Elevation)
- `pipeline/collect_schools.ts` — 배정초등학교
- `pipeline/building.ts` — 건축물대장 (vlRat/bcRat/세대수/내진)
- `pipeline/kapt.ts` — K-apt 단지정보
- `pipeline/collect_mgmt.ts` — 관리비 (V2 공용+개별)
- `pipeline/collect_audit.ts` — 회계감사
- `pipeline/collect_maintenance.ts` — 유지관리이력
- `pipeline/collect_delinquency.ts` — 장기수선충당금
- `pipeline/collect_pedia_clinics_naver.py` — 소아과 검색 (네이버 pcmap GraphQL `getNxList` + `department=소아청소년과` HIRA 진료과목 필터, curl_cffi 필수, `x-wtm-graphql` 헤더만으로 동작. 채택 = category 소아청소년과 OR 소아 전문의 ≥1 — 상호에 소아과 없는 의원도 잡힘(백운밸리 연세메디의원). 종합·대학병원 후순위, 2km→5km fallback, `--refresh` 전체 재검색, `ONLY_NAMES` 선별)
- `pipeline/collect_pedia.ts` — 소아과 고저차 (clinic 좌표 카카오 재확인 + Open-Meteo Elevation)
- `pipeline/collect_pedia_clinics.ts` — 소아과 검색 구버전 (카카오, fallback용 — 키워드 검색이라 내과/가정의학과 오염 가능)
- `pipeline/collect_violence.ts` — 학폭 (CAPTCHA)
- `pipeline/collect_unit_types.ts` — 건축물대장 전유부 면적별 세대수 (정밀, 신규)
- `pipeline/unit_types.ts` — K-apt 4분류 fallback (`fromKapt: true`)
- `pipeline/collect_naver_complex.ts` — 네이버부동산 complex_no 매핑
- `pipeline/fix_bjd_codes.ts` — 누락 bjd_code 카카오 보강
- `pipeline/kapt_search.ts` — 누락 kapt_code 검색

### 주요 데이터
- `data/apt_identity.json` — 1555개 단지 마스터 (식별자 통합)
- `data/building_info.json` — 건축물대장 (vlRat/bcRat/세대수/내진/구조)
- `data/kapt_info.json` — K-apt 단지정보
- `data/dong_coords_naver.json` — 동별 좌표
- `data/slope_results.json` — 고저차
- `data/school_map.json` — 배정초등학교
- `data/unit_types.json` — 면적별 세대수 (전유부 정밀 + K-apt fallback)
- `data/naver_complex_ids.json` — 단지명 → 네이버부동산 complex_no
- `data/mgmt_cost.json` — 관리비 (만원/세대/월)
- `data/school_violence_full.json` — 학폭 4개년
- `data/commute_results.json` — 출퇴근 측정 이력
- `data/_*` — 임시/디버그 파일 (.gitignore)

## API 키

- `.env`의 `PUBLIC_DATA_API_KEY` — 실거래가, 건축물대장
- `.env`의 `KAKAO_REST_API_KEY` — geocoding, 주소→좌표, 소아과
- `.env`의 `GOOGLE_API_KEY` — Elevation API
- `.env`의 `VITE_GOOGLE_MAPS_KEY` — Maps JavaScript API (백엔드·프론트 키 모두 단일 `.env`)
- `.env`의 `KAPT_API_KEY` — K-apt V2 (단지정보, 관리비, 회계감사, 유지관리 이력, 장기수선충당금 등)

## 상세 문서

- [docs/data-collection.md](docs/data-collection.md) — 데이터 수집 가이드
- [docs/file-structure.md](docs/file-structure.md) — 전체 파일/스크립트 구조
- [docs/scoring.md](docs/scoring.md) — 스코어링 로직 + 프론트엔드 구조
