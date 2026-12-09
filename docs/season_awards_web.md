# 시즌 어워즈(웹) — 프론트 선행 구현 · 서버 작업 핸드오프

경로 `#/phoenixpark-awards` · GNB `시즌어워즈`(어드민 `상점·이벤트 > 시즌어워즈` 공개 범위 토글로 노출).
목업: https://claude.ai/artifact/HnhhQ8tzp56rhVgEH5RjtT

서버보다 프론트를 먼저 만들었다. **지금은 목업 데이터**로 돌아가고, 서버가 생기면
`WebSeasonAwardsBinding`에서 `MockSeasonAwardsRepository` → `ApiSeasonAwardsRepository`로
바꿔 끼우면 화면·뷰모델은 그대로다. 화면 맨 아래 주황 **DEMO 패널**(시연 상태 7가지 ·
크루장/크루원)은 목업 저장소일 때만 뜬다.

## 파일

| 역할 | 파일 |
|---|---|
| 모델(= 응답 제안) | `lib/core/model/m_season_awards.dart` |
| 저장소 인터페이스 + 목업 | `lib/web/data/season_awards_repository_web.dart` |
| 뷰모델 | `lib/web/viewmodel/awards/vm_seasonAwards_web.dart` |
| 화면 | `lib/web/view/phoenixawards/v_phoenixAwards_web.dart` (+ `w_awards_*_web.dart`) |
| 바인딩 | `lib/web/routes/bindings_web.dart` → `WebSeasonAwardsBinding` |
| 테스트 | `test/season_awards_web_test.dart` |

## 규칙(화면이 전제하는 것)

- 라이브온을 켜고 **완주**하면 그 슬로프 완주 1회. 한 슬로프 **5회 완주**하면 응모 가능.
  (서버 응답의 `collected`는 눈송이 키 목록이지만 화면은 **길이만** 써서 `완주 n/5`로 보여준다 —
  키 이름은 서버 계약이라 그대로 둔다.)
- 5회 완주 슬로프 1개 = 응모권 1장, **직접 `응모하기`를 눌러야** 응모(완주만 하면 추첨에 안 들어감).
  1인 최대 4장, 난이도 무관.
- 크루: 내 완주가 크루 완주 횟수에도 쌓인다. 1인 회차당 최대 10회 반영, 100회면 달성
  → 크루당 응모권 1장. 목업에서는 **크루장만** 응모 버튼이 보인다.
- 회차(1월·2월)는 데이터를 따로 둔다. 회차 상태 `live → closed → drawn`.
  `closed`면 응모 버튼이 꺼지고 명단 공개·이의 신청 안내, `drawn`이면 당첨자 블록.
- 명단에는 닉네임·크루명·응모권 수만. 실명·전화번호는 절대 내려주지 않는다.

## API 제안

모두 로그인 필요(내 응모권·크루·저장된 응모 정보가 섞여 있다).

### `GET /api/awards/home/`
```json
{
  "season_label": "2027 SNOWLIVE",
  "current_round_id": "r2027-01",
  "rounds": [
    {"id": "r2027-01", "label": "1월 회차", "start_date": "2027-01-01", "end_date": "2027-01-31", "phase": "live"},
    {"id": "r2027-02", "label": "2월 회차", "start_date": "2027-02-01", "end_date": "2027-02-28", "phase": "upcoming"}
  ]
}
```
`phase`: `upcoming | live | closed | drawn`. D-day·`1/31(일)` 같은 날짜 문구는 프론트가 계산한다.

### `GET /api/awards/rounds/{id}/`
```json
{
  "round": {"id": "r2027-01", "label": "1월 회차", "start_date": "2027-01-01", "end_date": "2027-01-31", "phase": "live"},
  "max_tickets": 4,
  "me": {"nickname": "눈송이", "apply_info": {"name": "홍길동", "phone": "010-1234-5678"}},
  "prizes": [
    {"scope": "individual", "rank_label": "개인 1등", "title": "휘닉스파크 숙박권 스카이 로얄 스위트"},
    {"scope": "crew", "rank_label": "크루 1팀", "title": "200만원 상당 워크샵 지원 (객실 + 식사)"}
  ],
  "resorts": [
    {"id": "resort-0", "name": "휘닉스파크", "slopes": [
      {"id": "phoenix-3", "name": "호크", "level": "intermediate",
       "collected": ["needle", "star", "hex_plate", "fern", "graupel"],
       "latest_is_new": true, "entered": false}
    ]}
  ],
  "crew": {
    "id": "crew-1", "name": "눈길크루", "is_leader": true, "entered": false,
    "goal": 100, "per_member": 10, "min_members": 10,
    "members": [{"uid": "u0", "nickname": "보드타는곰", "is_leader": true, "is_me": false, "count": 10}]
  },
  "applicants": [{"nickname": "눈송이", "tickets": 1, "is_me": true}],
  "crew_applicants": [{"name": "휘팍보더스", "member_count": 24, "is_me": false}],
  "winners": [{"rank": 1, "name": "휘팍주민", "prize": "스카이 로얄 스위트"}],
  "crew_winners": [{"rank": null, "name": "주말스키단", "prize": "워크샵 지원 200만원 상당"}],
  "objection_period_label": "2/1~2/2",
  "draw_date_label": "2/4",
  "next_round_start_label": "2/1(월)"
}
```
- `me.apply_info`: 지난 응모 때 저장된 값. 없으면 `null`(프론트가 빈 폼).
- `collected`: 완주 키 목록(`needle | star | hex_plate | fern | graupel`). 길이가 곧 완주 n/5 — 화면은 길이만 쓴다.
- `latest_is_new`: 마지막 조회 이후 새 완주가 있으면 true(NEW 배지). 없어도 된다.
- `crew`: 크루가 없으면 `null`. `members[].count`는 **상한 미적용 원값** — 프론트가 10으로 자른다.
- `applicants`/`crew_applicants`: 내 줄(`is_me`)이 있으면 **맨 앞**에 두고 내려준다.
- `winners`/`crew_winners`: `phase == drawn`일 때만 채운다.
- 날짜 문구 3개(`*_label`)는 운영 정책이라 서버 문구 그대로 보여준다(바뀌어도 배포 불필요).
- `upcoming` 회차는 `resorts`·`applicants` 빈 배열이면 된다.

### `POST /api/awards/rounds/{id}/apply/`
```json
{"type": "slope", "slope_id": "phoenix-3", "name": "홍길동", "phone": "010-1234-5678", "agreed": true}
{"type": "crew", "name": "홍길동", "phone": "010-1234-5678", "agreed": true}
```
성공 응답은 갱신된 **회차 상세(위와 같은 모양)**. 실패는 4xx + `{"message": "…"}` —
프론트가 그 문구를 토스트로 보여준다. 서버가 막아야 하는 것:
- `phase != live` → "응모 기간이 끝났어요"
- 5회 미달 슬로프 / 이미 응모한 슬로프 / 응모권 4장 소진
- 크루: 완주 100회 미달 / 이미 응모 / (정책에 따라) 크루장 아님
- `agreed != true`

전화번호는 `^01[016789]-\d{3,4}-\d{4}$`로 받는다(프론트가 하이픈을 자동으로 넣는다).

## 결정 필요(목업 메모 그대로)

1. 1월 당첨자도 2월 **응모**는 할 수 있게 둘지(추첨에서만 제외).
2. 대상 스키장 범위: 전체 / 휘닉스파크만. (목업·목 데이터는 휘닉스파크만 채움)
3. 5회 완주 후 미응모자에게 푸시 알림 보낼지.
4. 전화번호 인증(SMS) 필요 여부.
5. 크루 응모 권한: 크루장만 / 크루원 누구나. (프론트는 `crew.is_leader`로 분기 —
   누구나로 정하면 서버가 항상 true를 주거나 프론트 분기만 지우면 된다.)

## 화면 메모

- 디자이너 손이 필요한 요소를 두지 않는다: 그라데이션·커스텀 페인터(눈송이·눈사람·티켓)·
  애니메이션·전용 색 없음. 색은 gray 스케일 + 브랜드 파랑(`SDSColor.snowliveBlue`, 주 버튼)만.
- **웹 공통 규격을 그대로 쓴다**(어워즈 전용 치수 없음):
  - 카드: 흰 바탕 · gray100 1px · 라운드 8. 제목 Bold 16(lh 24) · 본문 Regular 14 gray600(lh 20) ·
    보조 Regular 12 gray500(lh 16). extraBold·소수점 글자 크기 없음.
  - 버튼: 채움 snowliveBlue(hover 검정 10%) / 라인 gray200(hover gray50) / 비활성 gray200 + 흰 글자.
    전체폭은 `webActionButtonHeight`(PC 44 / 그 외 48) · 라운드 6, 카드 안 버튼은 높이 40 · 라운드 5
    (중고거래 판매하기와 같다). 리플·그림자·애니메이션 없음.
  - 지표 바: `WebStatsBar`(gray50 · 라운드 16) — 탭 위 `내 응모권 n/4장 | 크루 완주 n/100회`와
    명단 탭 `응모자 | 전체 응모권`. 오른쪽 링크는 `WebTitleRowLink`.
  - 탭: `WebTextTabs`(bold 16 · 세로선) — 회차·섹션·명단 개인/크루 모두 같은 것.
- 상단은 공용 `WebPageHeader('시즌 어워즈')` + 회차 탭 + 상태 한 줄 + **참여 방법 3줄(gray50 박스)** +
  **경품 패널 2장**(개인전·크루전을 PC 2열·모바일 1열로 나란히, 등수 칩 + 경품명, 1등만 Bold).
  안내 탭은 없앴다(헤더로 흡수).
  탭은 개인전·크루전·응모자 명단 셋. PC에서도 세로 한 줄(최대 폭 600).
- 진행 표시는 구간바(`AwardsSegments`, 완주 n/5)·점(`AwardsDots`, 응모권 n/4)·진행바(`AwardsProgressBar`, 크루 완주)뿐.
- **시즌 어워즈는 휘닉스파크 한 곳**이라 스키장 선택이 없다. 서버 `resorts`는 목록이지만 원소는
  휘닉스파크 하나고, 화면은 `resorts.first.slopes`만 쓴다.
- 개인전은 **슬로프 목록 카드 1장**(듀오링고 퀘스트 카드식 "제목 + 진행 + 할 일 목록"):
  머리에 `휘닉스파크 슬로프` + 오른쪽 `응모 가능 N`(파랑), 그 아래 gray50 묶음 띠로
  `지금 응모 가능 → 완주 진행 중 → 응모 완료`를 가른다(`awardsSlopeGroups`, 묶음 안은 서버 순서).
  행은 `이름 난이도 [NEW] ── 상태` 위에 `5칸 구간바(AwardsSegments) + 안내 문구`. 응모 가능 행만
  구간바가 snowliveBlue, 나머지는 gray900. 5회 미달 행은 버튼 대신 `n/5`만 둔다.
- 크루전은 `크루 카드 → 내 기여(1인 최대 10회) → 크루원별 기여` 순. 기여 목록은 5명까지 보이고
  `모두 보기`로 편다(나는 항상 맨 위).
- 문구 원칙: 용어는 `완주 / 응모권 / 기여` 셋만. `~해요`체로 끝맺고, 느낌표·`달성!` 같은 강조는 쓰지 않는다.
- 응모 팝업은 `showWebOverlayModal`(공용) — 제출 성공 시 같은 팝업이 완료 화면으로 바뀐다.
