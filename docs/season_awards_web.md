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

- 눈송이 5종(바늘·별·육각판·고사리·싸락). 라이브온을 켜고 **완주**하면 그 슬로프에서
  아직 없는 눈송이 1개 지급(중복 없음) → 5번 완주 = 도감 완성.
- 도감 1개 = 응모권 1장, **직접 `응모하기`를 눌러야** 응모(완성만 하면 추첨에 안 들어감).
  1인 최대 4장, 난이도 무관.
- 크루: 모든 눈송이가 크루 눈사람에도 쌓인다. 1인 회차당 최대 10개 반영, 100개면 완성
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
- `collected`: 받은 눈송이 키 목록(`needle | star | hex_plate | fern | graupel`). 길이가 곧 n/5.
- `latest_is_new`: 마지막 조회 이후 새로 지급된 눈송이면 true(NEW 배지). 없어도 된다.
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
- 미완성 도감 / 이미 응모한 도감 / 응모권 4장 소진
- 크루: 눈사람 미완성 / 이미 응모 / (정책에 따라) 크루장 아님
- `agreed != true`

전화번호는 `^01[016789]-\d{3,4}-\d{4}$`로 받는다(프론트가 하이픈을 자동으로 넣는다).

## 결정 필요(목업 메모 그대로)

1. 1월 당첨자도 2월 **응모**는 할 수 있게 둘지(추첨에서만 제외).
2. 대상 스키장 범위: 전체 / 휘닉스파크만. (목업·목 데이터는 휘닉스파크만 채움)
3. 도감 완성 후 미응모자에게 푸시 알림 보낼지.
4. 전화번호 인증(SMS) 필요 여부.
5. 크루 응모 권한: 크루장만 / 크루원 누구나. (프론트는 `crew.is_leader`로 분기 —
   누구나로 정하면 서버가 항상 true를 주거나 프론트 분기만 지우면 된다.)

## 화면 메모

- PC에서도 세로 한 줄(최대 폭 600). 히어로는 네이비 카드, 그 아래 탭 4개.
- 응모 팝업은 `showWebOverlayModal`(공용) — 제출 성공 시 같은 팝업이 완료 화면으로 바뀐다.
- 파랑은 브랜드색(`SDSColor.snowliveBlue`)으로 통일했고, 네이비·골드·초록만 이 화면 전용 상수.
