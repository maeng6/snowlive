# 데이터랩 UI 롤백 작업 로그 (hoon_4.6.33 복원 → 재작업 가이드)

> 작성: 2026-12-07 · 대상: Snowlive 웹 데이터랩(`lib/web/view/seasonpass/`)
> 현재 상태: **데이터랩 UI를 `hoon_4.6.33`(커밋 `fcb19566`) 버전으로 되돌려 QA 배포함.**
> 되돌리기 전의 "현재 버전" 데이터랩은 아래에 두 겹으로 보관되어 있어 **언제든 복구 가능**.

---

## 1. 지금 상태 요약

| 항목 | 값 |
|---|---|
| 되돌린 기준 | `hoon_4.6.33` = 커밋 `fcb19566` (2026-12-06) |
| 되돌린 범위 | `lib/web/view/seasonpass/` + `lib/web/viewmodel/seasonpass/` 전체 |
| 되돌림 방식 | 미커밋 작업트리 변경을 **git stash**로 보관 후 작업트리를 HEAD(=4.6.33과 동일) 상태로 복원 |
| 배포 | 웹 QA(`snowlive-web-qa.web.app`)만. **prod 미반영** |
| 공유 코어/백엔드 | **그대로 유지** — 쿠폰 백엔드 API, 궤적 페인터(core) 등은 되돌리지 않음 |

### 복구 수단(2중 백업)
1. **git stash**: `stash@{0}` — 메시지 `datalab_ui_revert_to_hoon_4.6.33`
2. **tar 백업**: `.datalab_backup_20261207_222016/datalab_working.tgz`
   - 담긴 경로: `seasonpass` 뷰·뷰모델, `lib/core/widget/ride/`, `lib/core/api/api_seasonPass.dart`

### 즉시 복구(= "지금 버전으로 되돌려")
```bash
cd /Users/maeng_6/project/snowlive
git stash pop            # stash@{0} 복원 (삭제됐던 신규 파일 포함)
flutter build web -t lib/main_web.dart
firebase deploy --only hosting:qa --project snowlive-cf446
```
> stash pop이 충돌나면 tar 백업으로 복구:
> `tar -xzf .datalab_backup_20261207_222016/datalab_working.tgz -C .`

---

## 2. 되돌리면서 빠진(=재작업 대상) 데이터랩 기능 일람

`hoon_4.6.33` → 현재(stash) 사이의 데이터랩 변경분. **다시 "현재 버전"으로 갈 때 포함되는 작업들**이며, 만약 4.6.33 기반에서 선별적으로 재구현한다면 이 목록이 체크리스트가 된다.

### 2-1. 신규 파일(4.6.33에는 없음)
- `w_dataLab_distribution_web.dart` — 대시보드 **분포/백분위/정규분포 그래프** 위젯
- `w_dataLab_metrics_web.dart` — 라이딩 지표(턴/반경/경사 등) 렌더 위젯
- `dataLab_toggle_prefs_web.dart` — 토글 설정(turn/radius/metrics/숨긴 필드) **영속화** 헬퍼
- `v_dataLabMultiRouteFull_web.dart` — **여러 경로 한 화면 보기**(멀티 루트) 풀스크린
- `w_dataLab_multiRoutePopup_web.dart` — 멀티 루트 팝업

### 2-2. 대시보드 (`v_dataLabDashboard_web.dart`) — 전면 개편 (약 +2,600줄)
- **그리드 재구성**: 번호(번호열) 추가, 점수/턴 묶음 헤더, 경로열까지 좌측 고정, 교차 음영(1/3 약하게), 턴밸런스 % 표기, PC 안내 힌트
- **PC 날짜별 그리드**: 날짜마다 최대 8행 + 내부 세로 스크롤, 헤더 고정, 8행 초과 시 우측 세로 스크롤바, 그리드 하단 가로 스크롤바
- **PC 페이지 스크롤 규칙**: 그리드 세로 스크롤 끝에서 페이지로 안 넘김 / **대시보드 영역은 마우스휠로 페이지 세로 스크롤**(최신 요청)
- **모바일 스티키**: 날짜+헤더가 그룹 끝 행까지 고정, 1번 보이면 해제, 날짜별 가로 스크롤 독립
- **대시보드 그래프**: 시계열 → **분포+백분위**로 교체, 정규분포식 재중심화 + x축 라벨, **합산점수 6각 레이더**, 카드 2열 정사각형 재배치, 턴반경 단일 그래프
- **상단 3카드 스키장 드롭다운 필터**, 전체 라이딩 기록 카드 제목/필드 토글, 라이딩 종합 스탯 + i 툴팁, 뱃지 헤더 이동, 가이드 칩, FAB 숨김 등

### 2-3. 경로보기 (`v_dataLabRouteFull_web.dart`, `w_dataLab_routeCanvas_web.dart`, `w_dataLab_routePopup_web.dart`)
- **턴 점 / 턴 반경 토글**, 지표 토글, 기본 8배속, ESC 닫기
- 멀티 스키장 드롭다운, 카카오맵 스타일(흰 음영 3배·폴리곤·케이싱) 어드민 패리티, 오토핏
- 모바일 단건 경로 화면 **알약 버튼 좌상단 세로 배치**(지표/턴/반경/배경) + 배경(지도) 토글

### 2-4. 결제화면 (`v_dataLabPaywall_web.dart`)
- **쿠폰 입력 UI**(코드 입력칸 + '쿠폰 적용' 버튼) → `vm.redeemCoupon()` 호출
  - ⚠️ **백엔드 쿠폰 API(`season/redeem-coupon/`)와 어드민 '데이터랩 관리'는 그대로 살아있음.** 프론트 입력칸만 빠진 상태라, 재작업 시 이 위젯만 다시 붙이면 됨.

### 2-5. 뷰모델 (`vm_seasonPass_web.dart`)
- `redeemCoupon(code)` 메서드(+약 31줄) — 쿠폰 코드 검증·적용·상태 재조회

### 2-6. 스타일 (`w_dataLab_style_web.dart`)
- 대시보드 폭/카드/그래프 톤 등 스타일 상수 추가·조정

---

## 3. 변경된 파일 목록(stash 기준)

```
lib/web/view/seasonpass/v_dataLabDashboard_web.dart       (대폭 개편)
lib/web/view/seasonpass/v_dataLabRouteFull_web.dart
lib/web/view/seasonpass/v_dataLabMultiRouteFull_web.dart  (신규)
lib/web/view/seasonpass/v_dataLabPaywall_web.dart         (쿠폰 입력)
lib/web/view/seasonpass/w_dataLab_routeCanvas_web.dart
lib/web/view/seasonpass/w_dataLab_routePopup_web.dart
lib/web/view/seasonpass/w_dataLab_multiRoutePopup_web.dart (신규)
lib/web/view/seasonpass/w_dataLab_distribution_web.dart    (신규)
lib/web/view/seasonpass/w_dataLab_metrics_web.dart         (신규)
lib/web/view/seasonpass/dataLab_toggle_prefs_web.dart      (신규)
lib/web/view/seasonpass/w_dataLab_style_web.dart
lib/web/viewmodel/seasonpass/vm_seasonPass_web.dart        (redeemCoupon)
```
> 참고: `lib/core/widget/ride/`(궤적 페인터·카카오맵)와 `lib/core/api/api_seasonPass.dart`는
> 되돌리지 않고 현재 상태 유지(공유 코드라 다른 화면 영향 방지). 되돌린 4.6.33 경로보기와도 호환되어 빌드·배포 정상.

---

## 4. 재작업 결정 포인트

- **전체 복구**: `git stash pop` → 지금(개편) 버전 그대로. (가장 간단, 위 §1 명령)
- **선별 복구**: 4.6.33 디자인을 유지하되 특정 기능만 재이식. 우선순위 추천
  1. **쿠폰 입력칸**(§2-4) — 백엔드가 이미 살아있어 프론트만 붙이면 즉시 동작
  2. 경로보기 토글/멀티 루트(§2-3)
  3. 대시보드 그래프·그리드 개편(§2-2) — 분량이 가장 큼

---

## 5. 히스토리 메모
- 이 데이터랩 개편 일체는 **커밋되지 않은 작업트리 변경**이었음(맹푸쉬 전). 그래서 `hoon_4.6.33` 커밋 자체에는 들어있지 않고, stash/tar로만 보존됨.
- prod는 한 번도 반영 안 됨(QA 전용). 되돌리든 복구하든 QA만 영향.
