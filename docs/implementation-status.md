# 구현 현황

최종 갱신: 2026-11-30 (Asia/Seoul). 작업 경로 `C:\Users\jack4\Android_Project`, 브랜치 `feat/firebase-account-storage`.

## 계정·데이터 저장 보완 (2026-11-30)

- `lib/core/firebase_config.dart`로 `USE_FIREBASE` 환경 검증을 분리했다. 일부 `FIREBASE_*` 키나 `GATE_LAT`/`GATE_LNG`가 누락·공백·범위 초과이면 누락 키 이름만 안내하고 실제 모드를 차단하며 시연 모드로 대체하지 않는다.
- `lib/core/firebase_bootstrap.dart`에서 중복 초기화 방지, Firestore 영구 캐시 비활성화 유지 후 에뮬레이터(Auth 9099·Functions 5001·Firestore 8080·Storage 9199) 연결, 앱 시작 시 `FirebaseAuth.instance.authStateChanges().first` 대기를 추가해 재실행 시 저장된 로그인 세션을 복원하도록 보완했다.
- `FirebaseRepository`에 비로그인 업로드 차단, 5MB/빈 파일 검사, 이미지 매직 바이트 기반 `contentType` 감지, 이메일 공백 제거, Callable JSON 숫자(`num → int`)·메시지 맵 정규화, `errors.dart`의 Storage `FirebaseException` 안내 및 확정 거절 분류를 추가했다.
- `functions/src/index.js`의 Callable 입력 객체 정규화, 선택적 `STORAGE_BUCKET` 지원, 생성 재시도 트랜잭션 만료 일관성을 보완했다.
- 앱/서버 설정·정문 좌표 일치 사전 점검(`tools/check-firebase-config.mjs`), Firebase 설정을 반영한 APK 빌드 옵션(`tools/build-android.ps1 -FirebaseConfig`, 임시 복사본 비밀파일 제외), 전체 에뮬레이터 영속성·다중 계정 공유 검증 스크립트(`tools/test-firebase-persistence.mjs`)를 추가했다.
- 검증: Functions `npm test` **11개 통과**(기존 8개 + 설정 검증 3개), `npm run check` 통과, `tools/*.mjs` 구문 검사 및 `tools/build-android.ps1` 구문 검사 통과. 작업 환경에 Flutter SDK와 Firebase CLI 에뮬레이터가 없어 `dart format`·`flutter analyze`·`flutter test`는 PR CI에서 확인하며, 실제 Firebase 프로젝트 배포·두 대의 실제 휴대폰 연동은 별도 검증이 필요하다.

## 모집 상태 자동 갱신 (2026-11-30)

- 주변·내 모집·채팅 목록이 표시된 화면에서는 30초마다 인증된 `listRecruitments` Callable을 다시 조회한다. 모집 상세는 15초마다 `getRecruitment`를 조회한다. 앱이 백그라운드에 있거나 다른 화면·확인 시트가 위에 있으면 자동 조회를 건너뛰며, 앱 복귀 시 즉시 재조회한다.
- 자동 조회 실패 시 마지막 성공 목록과 상세를 유지하고 오류를 표시한다. 상세는 재검증에 성공할 때까지 참여·취소를 잠근다. 서버의 상태 전이·권한·응답 계약은 변경하지 않았다.
- 목록 API가 서비스 지역 전체를 읽으므로 운영 규모에서 조회 비용과 응답 시간을 측정하고 페이지네이션·이벤트 기반 갱신을 검토해야 한다. 실제 두 계정의 클라우드 동시 갱신과 기기 네트워크 장애는 별도 검증이 필요하다.

## 채팅 증분 조회·이전 대화 (2026-11-30)

- Firestore 클라이언트 접근 차단은 유지하고, 목록·상세와 같은 규칙(화면이 맨 위·앱 포그라운드일 때만, 복귀 시 즉시)으로 3초마다 폴링한다.
- 처음에는 최신 30개를 받고, 이후에는 마지막 메시지 시각 − 10초 이후만 조회해 ID로 중복을 제거한다. 100개 전체 재조회를 없앴다.
- 역순 목록으로 최신 메시지를 바닥에 고정한다. 위로 올리면 30개씩 이전 대화를 불러오고, 위를 읽는 중 도착한 메시지는 "새 메시지 N개" 칩으로 알린다.
- 폴링 중 네트워크 오류는 대화를 유지하고 다음 주기에 재시도한다. 권한 거부가 확정된 경우에만 입력을 막는다.
- 서버 `listMessages`: `limit`·`since`·`before{at,id}`를 추가하고 응답에 `id`를 추가했다. 커서 없는 호출은 기존과 같다. 폴링마다 실행하던 모집 트랜잭션을 단순 읽기로 바꿨다.
- 검증: Functions `npm test` **8개 통과**(채팅 조회 조건 1개 추가), `npm run check` 통과. Dart 쪽은 저장소 페이지 단위 테스트 1개와 채팅 자동 수신 위젯 테스트 1개를 추가했다. **작성 환경에 Flutter SDK가 없어 `dart format`·`flutter analyze`·`flutter test`는 PC에서 실행해야 한다.** Firestore 커서 쿼리는 에뮬레이터 통합 검증이 필요하다.

이전 시연 UI 검증: 2026-11-25 (Asia/Seoul).

## 구현

| 기능 | 현재 상태 | 남은 확인 |
| --- | --- | --- |
| UI 설계서 적용 | 라임/초록·Pretendard·상품 사진·4개 탭·다크 모드·글자 확대 | 실제 사용자 사용성 |
| 로그인·회원가입 | 독립 화면, 입력 검증, 비밀번호 확인, SDK 연결, 로그아웃·재로그인 | 본인 Firebase 앱 연결 후 실제 계정 |
| 시연 계정 | 명시적 로그인, 메모리 계정별 구분·중복 이메일·잘못된 비밀번호 거부, 실행 종료 시 초기화 | 운영 인증으로 사용하지 않음 |
| 주변·내 모집 | 기준점·반경·사진 카드·필터·전체 서비스 지역의 내 모집 | 실제 GPS·권한 |
| 모집 상세·참여 | 참여/취소 확인, 참여자 목록, 별도 매칭 완료, 응답 유실 후 재조회 | Firestore 동시성·마감 경합 |
| 모집 등록 | 제품/조건/장소 3단계, 값 유지·종료 확인, 지도 오류 재시도, 요청 ID 재조회 | 실제 사진·지도·Storage |
| 오프라인 등록 | Firebase 네이티브 앱의 원문·사진 지속 저장, 계정별 복원, 연결 복구/앱 재개 시 자동 전송, 대기/완료 구분 | 팀 클라우드 연결, 실물 기기·iOS·프로세스 강제 종료 후 복원 |
| 채팅 | 매칭 참여자 전용 목록/대화, 3초 증분 폴링(since)·이전 대화 페이지(before)·새 메시지 칩, 전송 오류·동일 ID 재시도 | 실제 두 계정·권한·네트워크, Firestore 커서 쿼리 |
| 앱 내 알림 | 앱에서 확인한 등록·참여 상태, 누르면 최신 상세 조회 | 외부 상태 전환 실시간 수신 |
| 푸시 | 미구현, 개발 문서에 상태 기록 | FCM·권한·토큰·이벤트·딥링크 |
| Firebase 준비 | defines 예제·설정 검증·세션 복원·에뮬레이터 연결·설정 점검/영속성 스크립트·연결 가이드 | 실제 프로젝트 생성·연결·배포·두 기기 공유 |

## 오프라인 등록 확장 (2026-11-30)

- 사용자 요청으로 실제 계정의 모집 생성 요청·사진만 지속 저장하도록 범위를 확장했다. 기본 메모리 시연 데이터와 모집 목록은 영구 저장하지 않는다. 서버 Callable·Firestore/Storage 규칙·참여/매칭 계약은 유지했다.
- 등록 전에 앱 지원 디렉터리의 요청별 파일을 확정한다. 계정당 10건·사진당 5MB이며 디스크 실패 시 성공 표시/네트워크 전송을 하지 않는다. 손상 파일도 삭제하지 않는다.
- 연결 복구·앱 재개·활성 상태 타이머에서 기존 ID 조회 → 없으면 같은 사진 경로 업로드 → 같은 requestId 생성 순서로 재시도한다. 응답 유실·동시 재시도·계정 전환을 방어하고 마감·명확한 거부는 확인 상태로 남긴다.
- 내 모집의 전송 대기함, 실패한 목록에서도 작성 가능한 버튼, 오프라인에서 설정된 정문을 고르는 동작, 한국어 통신 오류를 추가했다. 서버 확인 전에는 등록 완료로 표시하지 않는다.
- 최신 main의 모집 상태 갱신·채팅 페이지 기능을 함께 유지했다. 조용한 자동 갱신 중 등록이 완료돼도 진행 중인 이전 응답 뒤에 목록을 재조회하도록 통합하고 회귀 검사를 추가했다.
- `dart format lib test integration_test`: 완료. `flutter analyze --no-pub`: No issues found. `flutter test --no-pub`: **37개 통과**. 최신 main의 기존 16개와 오프라인 관련 21개이며 사진 지속 저장·Controller/저장소 복원·ID 멱등성·만료·계정 격리·저장 한도·일시 오류 백오프·큰 글씨·실제 3단계 폼·자동 갱신 중 등록 완료를 포함한다.
- Functions `npm test`: **8개 통과**, `npm run check`: 통과. 오프라인 기능에서는 서버 소스와 권한 규칙을 변경하지 않았다.
- 최신 main 통합 전 기능 개발 단계의 Android `HungryStudent_API_36_1` + 로컬 Auth/Functions/Firestore/Storage 통합 검사 **2개 통과**. 비행기 모드 켜기 + Wi-Fi/데이터 끄기 → 기기 저장/Controller 복원 → 비행기 모드 끄기 + 연결 복구 → 실제 SDK 사진 업로드·Callable 등록·서버 조회·문서 1건·대기 파일 삭제를 확인했다. 별도 검사에서 서버 저장 직후 응답을 유실시킨 뒤 생성 호출 1회·문서 1건도 확인했다. 최신 main 통합 후에는 이 Android 검사를 재실행하지 않았다.
- Android 디버그에서만 로컬 에뮬레이터 주소의 HTTP를 허용했다. `config/firebase.emulator.example.json`은 demo 프로젝트용 가짜 앱 값이며 운영 키가 아니다. 로컬 Functions는 호스트 Node 24에서 실행됐으며 운영 Node 22 배포 검증은 아니다.
- 기능 개발 단계의 `flutter build apk --debug --no-pub --dart-define-from-file=config/firebase.emulator.example.json`: 성공. 별도 APK는 `output/android/app-offline-emulator-debug.apk`이며 로컬 Firebase 서버를 켜고 사용하는 테스트용이다. 이 APK는 최신 main 통합 전 빌드다.

Controller/저장소 재생성과 Android 프로세스 강제 종료는 다른 검사다. 프로세스 강제 종료 후 복원, 실물 단말·iOS·실제 클라우드, OS 백그라운드 전송·성능 수치는 미검증이다. 자동 전송은 앱이 활성 상태일 때 수행하며 종료 중 전송을 보장하지 않는다. 팀 Firebase 담당자의 연결 계약과 실행/촬영 방법은 [오프라인 등록](offline.md)에 기록했다.

## 2026-11-24 검증

- `dart format lib test`: 완료.
- `flutter analyze --no-pub`: No issues found.
- `flutter test --no-pub`: **10개 통과**. 가입 확인 일치, 가입 후 참여 확인·매칭·채팅 저장·로그아웃/재로그인, 작성 종료 확인·입력 유지, 내 모집의 반경 독립, 참여 응답 유실 재조회, 320×700·글자 200%·다크 모드, 실제 설정 실패 시 시연 대체 차단, 시연 계정·멱등성·상태 규칙, 시스템 뒤로 가기의 상세·탭·회원가입·종료 확인.
- `functions/npm test`: **7개 통과**. 기존 서버 계약·권한·트랜잭션 코드는 이번 변경에서 유지했다.
- `functions/npm run check`: 통과.
- Firebase CLI 15.37.0 Auth 에뮬레이터: 가입·중복 이메일·잘못된 비밀번호·같은 UID 로그인·약한 비밀번호 거부 통과. REST 서비스 통합 검사이며 Flutter의 실제 Firebase 연결 검증은 아니다.
- `flutter build apk --debug --no-pub`: 성공.
- `flutter run -d emulator-5554 --no-pub --no-resident`: 성공. AVD `HungryStudent_API_36_1`의 MainActivity·로그인 화면과 한글/아이콘 렌더링 확인. 수집한 AndroidRuntime/Flutter 오류 로그 없음.
- UI PNG 12개를 생성해 로그인·회원가입·주변·상세·확인 시트·매칭·채팅·마이·작성·내 모집·확대 다크 화면을 확인했다. `output/ui`에 저장하며 Git에는 포함하지 않는다. `native-login.png`는 Android 실행 화면이다.

실제 클라우드 프로젝트·Firestore 동시성·Storage 규칙 통합, Android 실물 기기·iOS·지도/사진 권한, 오프라인 기기 E2E, 성능 수치는 미검증이다. 메모리 시연·Auth 로컬 통합·Android 시연 실행을 각각 구분한다.

## 영상 촬영용 임시 데이터

- 기본 시연 모집을 8건으로 확장했다. 주변 반경 500m/1km/2km에서 각각 1/4/8건을 확인할 수 있다.
- 시연 계정의 내가 연 모집·참여한 모집에 모집 중/매칭 완료/모집 취소를 준비했다. 참여 취소용 모집과 마지막 자리 참여로 매칭되는 모집을 포함한다.
- 매칭된 두 모집에 예시 대화 4개·3개를 넣었다. 새 회원가입 계정에는 기존 개인 모집·채팅을 연결하지 않는다.
- 재실행하면 초기 상태로 돌아가며 마감과 메시지 시각은 실행 시점 기준이다. Firebase 데이터·API·권한 코드는 변경하지 않았다.
- `dart format lib test`, `flutter analyze --no-pub`: 완료, No issues found.
- `flutter test --no-pub --dart-define=CAPTURE_UI=true`: **12개 통과**. 기존 10개에 촬영 데이터 불변식·채팅 권한과 촬영 계정의 내 모집/채팅/답장 흐름을 추가했다.
- Functions 단위 7개 및 구문 검사, 로컬 Auth 에뮬레이터 통합 검사를 다시 실행해 통과했다. Auth 검사는 임시 모집의 Firestore 통합 검사가 아니다.
- 촬영용 위젯 화면 4장을 추가 확인했다. Android 디버그 APK는 `output/android/app-debug.apk`에 갱신했다. 실제 영상 녹화와 이번 데이터 버전의 Android 기기 조작은 수행하지 않았다.
- 촬영 순서는 `docs/demo-video.md`, 데이터 원본은 `lib/features/recruitment/data/demo_data.dart`에 기록했다.

## 한성대학교 지도 시작점 (2026-11-25)

- 공식 캠퍼스맵의 정문(안내실), building ID 4에서 위도 37.58323278825486 / 경도 127.01038751364028을 확인했다. `docs/maps.md`에 근거를 기록했다.
- 시연 기본 지도·정문 검색·위치 실패 복귀 기준·모집 8건을 한성대학교 정문 주변으로 옮겼다. 이미 선택한 수령 장소는 유지한다. 수령 장소·모집·거래는 계속 가상 데이터다.
- 기본 표시 이름을 한성대학교 정문으로 바꿨다. 실제 Firebase 모드의 좌표 명시·앱/서버 동일 설정 요구는 유지한다.
- 지도 공급자는 기존 OpenStreetMap이다. 네이버·카카오·Google Maps의 연결 방식과 공식 문서를 `docs/maps.md`에 정리했다.
- `dart format lib test`, `flutter analyze --no-pub`: 완료, No issues found. `flutter test --no-pub`: 12개 통과. 새 기준점에서도 500m/1km/2km 시연 목록 1/4/8건과 글자 200% 화면이 통과했다.
- Functions 단위 7개·구문 검사, 로컬 Auth 에뮬레이터 검사 통과. Auth 검사는 지도 타일 표시 검사가 아니다. 실제 GPS·지도 타일 표시·운영 Firebase의 정문 설정은 별도 검증이 필요하다.

## 촬영용 화면 문구 정리 (2026-11-25)

- 사용자 요청에 따라 로그인/가입·탭 상단·마이·알림·종료 확인에서 시연·샘플·개발 연결 안내를 제거했다. 빠른 진입은 **바로 시작하기**, 계정 설명은 **이메일 계정**, 알림 설명은 **모집 상태 알림**으로 표시한다.
- 기본 계정 이메일은 `student@example.com`으로 바꾸고, 가상 수령 장소 이름의 시연 접두어를 제거했다. 데이터 공급자·초기화 정책·서버 실패 처리·Firebase 실제 연결 상태는 유지한다. 개발 문서에는 메모리 시연이라는 사실과 미검증 범위를 계속 기록한다.
- `dart format lib test`·`flutter analyze --no-pub`: 완료, No issues found. Flutter 테스트 12개와 Functions 단위 7개·구문 검사, 로컬 Auth 에뮬레이터 검사 통과.
- 로그인·회원가입·주변·상세·채팅·마이·큰 글씨 화면을 PNG로 재생성했다. 화면 문자열 검색에서 시연·샘플·데모·연결 준비 문구가 남지 않은 것을 확인했다. 실제 설정 오류 화면의 안내와 실제 서비스/시연 저장소 분리는 유지한다.
- Android 디버그 APK 빌드 성공, `output/android/app-debug.apk` 갱신. 이번 버전의 실제 단말 조작·영상 녹화는 별도로 진행한다.

## 다음 단계

본인 Firebase 프로젝트를 준비하고 확인한 한성대학교 정문 좌표를 앱·서버에 동일하게 설정해 `docs/firebase-setup.md`대로 연결한다. 이후 두 계정 동시 참여·마감·Storage·네트워크 장애를 검증하고 FCM을 구현한다. 단일 캠퍼스 전체 조회는 운영 규모에 맞게 지리 인덱스·페이지네이션으로 확장한다.
