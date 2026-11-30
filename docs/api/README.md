# Callable API 명세 v0.1

리전 `asia-northeast3`, 모든 함수 Firebase Auth 필수. uid는 서버 request.auth에서만 가져온다.
HTTPS Callable 프로토콜과 SDK를 사용한다. 임의 REST 경로를 만들지 않는다.
키 camelCase, 금액 정수 원, 거리 m, deadline/at UTC ISO-8601, lat/lng 십진 도.

## 모집 응답
`{id, product, quantity, price, estimate, target, ownerId, members: string[], deadline, place, lat, lng, photo, status, createdAt?}`
status: `open | matched | cancelled`. 인원은 members.length. photo는 Storage 경로.

| 함수 | 요청 | 응답 | 주요 검증 |
| --- | --- | --- | --- |
| listRecruitments | `{lat, lng, radius: 500|1000|2000}` | 모집 배열 | 인증·좌표·서비스 반경 AND 검색 반경, 거리순 |
| getRecruitment | `{id}` | 모집 | 인증·존재·마감 갱신 |
| createRecruitment | `{requestId, product, quantity, price, estimate, target, deadline, place, lat, lng, photo}` | 모집 | 사진 실존·소유 경로, 필수값·금액·인원·미래 마감·정문 반경 |
| joinRecruitment | `{id}` | 모집 | 트랜잭션으로 마감·모집 상태·정원·중복 재검증 |
| cancelParticipation | `{id}` | 모집 | 모집 중, 모집자 불가, 본인만 제거 |
| listMessages | `{id, limit?, since? \| before?}` | `[{id,uid,text,at}]` | 매칭 참여자만, (at, 문서 ID) 오래된→최신 순. 아래 채팅 페이지 참고 |
| sendMessage | `{id,requestId,text}` | `{ok:true}` | 매칭 참여자만, 1~1000자, 동일 요청 ID 중복 없음 |

requestId/id는 영문·숫자·하이픈·밑줄 1~100자. 모집 생성 ID: uid_requestId.
동일 requestId의 재호출은 최초 결과를 반환한다. 내용을 바꿀 때는 새 요청으로 처리해야 한다.
응답 유실 시 생성은 같은 requestId, 참여는 getRecruitment 재조회 후 필요할 때만 수동 재시도한다.
Firebase 네이티브의 생성 재시도는 로컬 대기함에서 자동 수행한다. uid_requestId 조회 → not-found일 때만 같은 사진 경로·requestId로 생성한다. 만료 전 이미 저장된 요청은 기존 결과를 반환해야 하며 인증·일시 장애를 not-found로 바꾸면 안 된다. 대기 중 원문·ID는 변경하지 않는다. 함수·입력/응답은 유지했다. [전송 대기 계약](../offline.md).
회원가입/로그인/로그아웃은 Firebase Auth SDK. 사진 업로드는 Storage SDK.

2026-11-24 UI: 서비스 지역 전체 목록을 `listRecruitments`에 정문 좌표·radius=2000으로 요청한다.
주변 탭은 이 결과에 선택 기준점·반경을 추가 필터링한다. 내 모집·채팅은 같은 서비스 지역
결과에서 uid의 소유/참여·상태를 필터링하므로 주변 검색 반경에 따라 내 이력이 사라지지 않는다.
서버 API·트랜잭션·인가 계약은 변경하지 않았다.

## 채팅 페이지 (2026-11-30)
- `limit`: 1~100, 기본 100. 커서 없이 호출하면 최신 `limit`개를 반환한다(기존 호출과 호환).
- `since`: ISO-8601. `at > since`인 메시지를 오래된 순으로 최대 `limit`개. 앱의 3초 폴링용.
- `before`: `{at, id}`. 그 메시지보다 이전인 최신 `limit`개를 오래된 순으로. 이전 대화 불러오기용.
- `since`와 `before`는 함께 보낼 수 없다(`invalid-argument`). 정렬·커서 기준은 `(at, 문서 ID)` 전체 순서다.
- `at`은 커밋 전 서버에서 정해져 늦게 보이는 메시지가 있을 수 있다. 앱은 마지막 `at` − 10초부터 다시 조회하고 `id`로 중복을 제거한다.
- 권한 확인은 트랜잭션 없이 모집 문서를 한 번 읽는다. matched는 종료 상태라 폴링 중 바뀌지 않는다.

## 오류
`unauthenticated`: 로그인 필요. `invalid-argument`: 필수값·형식 오류.
`not-found`: 유효하지 않은 모집. `permission-denied`: 채팅 권한 없음.
`failed-precondition`: 정원·상태·마감·지도 설정·사진 검증 실패.
`internal` 또는 시간 초과: 성공 단정 금지. 생성 대기함은 최신 상태 확인 후 같은 ID로 자동 재시도하고 참여·취소·채팅은 기존 재조회·수동 재시도 정책을 따른다.
Callable SDK의 code/message를 이용하고 예외 전체·인증값은 사용자 화면/로그에 노출하지 않는다.

## FR-05 후속 계약 (미구현)
기기별 FCM 토큰은 본인만 등록/삭제. 서버 상태 전환 이벤트로 outbox 작성.
이벤트 ID는 모집 ID+상태 버전으로 중복 방지. 전송 실패 재시도와 무효 토큰 정리.
알림 payload에는 모집 ID만 담고 앱에서 getRecruitment를 호출한다.
푸시 실패는 참여·매칭 트랜잭션을 되돌리지 않는다.
