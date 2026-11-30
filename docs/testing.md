# 검증 계획

## 자동 검증
flutter analyze, flutter test, functions의 npm test/node --check.
도메인 단위 테스트는 규칙 검증이며 실제 Firestore 동시성 증명이 아니다.

UI 개편 자동 검사: 이메일/비밀번호 확인·가입·재로그인, 참여 확인 전 요청 없음,
참여 응답 유실 재조회, 매칭·채팅 실제 저장, 내 모집 반경 독립, 작성 종료 확인,
320×700에서 글자 200%와 다크 모드. `flutter test --dart-define=CAPTURE_UI=true`는
`output/ui`에 PNG도 기록한다. 회원가입 테스트는 메모리 Repository이며 클라우드를 사용하지 않는다.

Auth 서비스 통합 검사:
`npx firebase-tools emulators:exec --only auth --project demo-hungry-student "node tools/test-auth-emulator.mjs"`.
가입·중복 이메일·잘못된 비밀번호·재로그인·약한 비밀번호를 로컬 Firebase Auth에서 확인한다.
전체 에뮬레이터 영속성·다중 계정 공유 통합 검사:
`node tools/check-firebase-config.mjs`로 앱/서버 설정과 정문 좌표 일치를 사전 점검하고,
`GATE_LAT=37.58323278825486 GATE_LNG=127.01038751364028 npx firebase-tools emulators:exec --only auth,firestore,functions,storage --project demo-hungry-student "node tools/test-firebase-persistence.mjs"`로
계정 재로그인 UID 유지, Firestore 직접 접근 차단, Storage 본인 경로 규칙, 두 계정 간 모집 생성·조회·매칭·채팅 공유를 검증한다.
실제 Firebase 계정과 클라우드 Firestore/Storage 인가·동시성 검사는 별도로 수행한다.

| TC | 관련 요구사항 | 검증 |
| --- | --- | --- |
| TC-01 | FR-01 | 반경 경계 안/밖, 서비스와 검색 반경 교집합, 위치 거부·5초 실패 정문 전환 |
| TC-02 | FR-02 | 정상 등록·사진 실패·필수 누락·목표 1명·과거 마감·지역 밖·동일 요청 재시도 |
| TC-03 | FR-03/NFR-03 | 마지막 한 자리 두 계정 동시 신청, 동일 요청 3회, 취소·마감 경합 |
| TC-04 | FR-04 | 매칭 전·비참여자의 메시지 조회/전송 거부, 매칭된 참여자 허용 |
| TC-05 | FR-05 | 푸시 미구현으로 보류 |
| TC-06 | NFR-01 | 동일 기기·네트워크·데이터에서 각 화면 20회, 목표 19회 이상 |
| TC-07 | NFR-02 | 오프라인 오류 안내, 추가 참여 전송 0건, 등록은 대기 보관 후 연결 복구 시 자동 전송, 응답 유실 후 서버와 일치 |
| TC-10 | FR-06 | 오프라인 등록 원문·사진 지속 저장, 재시작 복원, 복구 후 같은 ID 자동 전송, 응답 유실 시 1건 |
| TC-11 | FR-06 | 계정 전환/비활성 중 전송 차단, 디스크 실패 보존, 마감·입력 거부 수동 확인, 손상 파일 보존 |
| TC-09 | NFR-04 | 비로그인 요청 거부·채팅 인가·HTTPS·로그 비밀정보 노출 0건 |

## 에뮬레이터·실제 서비스 필수 확인
1. Auth 두 계정 A/B를 생성하고 모집자 C가 target=2인 모집 생성.
2. A/B로 joinRecruitment를 동시에 호출. 성공 1건, members 길이 2, status matched 확인.
3. 성공 계정으로 동일 신청 3회. 중복·초과 0건 확인.
4. 매칭 후 cancelParticipation 거부 확인.
5. open 모집에서 모집자 취소 거부, 일반 참여자 취소 및 반복 취소 확인.
6. deadline 경계 전후·스케줄러 호출·참여 경쟁에서 최종 상태 및 정원 확인.
7. 인증 없는 모든 callable 거부, Firestore 직접 read/write 거부.
8. 비참여자의 listMessages/sendMessage 거부. 본인 아닌 Storage 경로 업로드 거부.
9. create/send 응답 유실 후 같은 requestId 재전송 시 문서·메시지 1건 확인.
10. 기기 네트워크 차단 후 최신 상태 확인 전 추가 참여 불가 확인.

실제 클라우드, Android/iOS 기기, 권한 대화상자, 네트워크 장애와 성능 검증은 별도 수행한다.
실행 결과는 implementation-status에 기록한다.

## 오프라인 등록 확장

`test/offline_recruitment_test.dart`는 실제 임시 디렉터리와 재생성한 Controller/저장소로 사진 보존·복원·ID를 검사한다. 서버 오류·응답 유실·연결 이벤트는 테스트용 Repository/모니터로 제어한다. 큰 글씨 대기함과 목록 오류 중 작성 버튼도 검사한다.

`integration_test/offline_firebase_test.dart`는 Android의 실제 Firebase SDK와 로컬 Auth/Storage/Callable/Firestore를 사용한다. 기본 모드는 연결 감지 상태만 주입하며 `TEST_DEVICE_NETWORK=true`는 실제 에뮬레이터 네트워크 전환을 기다린다. 실제 서버 저장 직후 응답 유실을 주입하고 대기함 복원 후 생성 호출 1회·문서 1건을 확인한다. demo 프로젝트·에뮬레이터 플래그를 강제하여 운영 프로젝트에서는 실행을 거부한다. [실행 방법](offline.md).

Controller/저장소 재생성은 Android 프로세스 종료와 구분한다. iOS·실물 단말·클라우드·OS 백그라운드 전송 검증을 대신하지 않는다.
