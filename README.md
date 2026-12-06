<p align="center">
  <img src="docs/images/readme/cover.svg" alt="배고픈 자취생 — 필요한 만큼, 가까운 이웃과." width="100%">
</p>

<p align="center">
  <strong>자취생을 위한 지역 기반 공동구매 모집 · 매칭 앱</strong><br>
  한성대학교 고급모바일프로그래밍 7반 · 2026학년도 2학기 팀 프로젝트
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.47.7-02569B?style=flat-square&amp;logo=flutter&amp;logoColor=white" alt="Flutter 3.47.7">
  <img src="https://img.shields.io/badge/Dart-3.13.5-0175C2?style=flat-square&amp;logo=dart&amp;logoColor=white" alt="Dart 3.13.5">
  <img src="https://img.shields.io/badge/Firebase-Auth%20%7C%20Firestore%20%7C%20Functions-FFCA28?style=flat-square&amp;logo=firebase&amp;logoColor=222222" alt="Firebase Auth, Firestore, Functions">
  <a href="https://github.com/sasiljangnan2/Android_Project/actions/workflows/ci.yml"><img src="https://github.com/sasiljangnan2/Android_Project/actions/workflows/ci.yml/badge.svg?branch=main" alt="Flutter and Functions CI"></a>
</p>

<p align="center">
  <a href="https://youtu.be/Zz1BCOYyWYc"><strong>시연 영상</strong></a>
  &nbsp; · &nbsp;
  <a href="https://docs.google.com/document/d/1b8hLIY2wZRmlKNUzF5IRWB1T5RDnQktpxhPFkBQY62k/edit?usp=sharing"><strong>최종 결과보고서</strong></a>
  &nbsp; · &nbsp;
  <a href="https://docs.google.com/presentation/d/1mNupTDLWZvoqUiunBwKmcmP0TeLJAkwTENfhS2Z127Q"><strong>UI 설계서</strong></a>
</p>

<p align="center">
  <a href="#프로젝트-소개">소개</a> ·
  <a href="#주요-화면">화면</a> ·
  <a href="#주요-기능">기능</a> ·
  <a href="#기술-구성과-설계">기술과 설계</a> ·
  <a href="#실행-방법">실행 방법</a> ·
  <a href="#팀원">팀원</a>
</p>

## 프로젝트 소개

**달걀 30구는 혼자 먹기엔 많고, 함께 살 사람을 찾기는 번거롭습니다.**

배고픈 자취생은 대학 주변에서 식재료를 함께 구매할 사람을 찾고, 참여 인원을 모은 뒤 수령 약속까지 정할 수 있는 모바일 앱입니다. 여러 게시글과 단체 채팅에 흩어져 있던 상품 정보, 위치, 인원, 마감을 한곳에 모았습니다.

| 대상 | 해결하려는 불편 | 앱에서 제공하는 흐름 |
| --- | --- | --- |
| 한성대학교 주변 자취생과 1인 가구 학생 | 대용량 식재료를 혼자 소비하기 어려움 | 사진과 조건을 올려 함께 나눌 사람 모집 |
| 가까운 공동구매를 찾는 참여자 | 거리·가격·남은 자리를 따로 확인해야 함 | 반경별 목록에서 조건을 비교하고 참여 |
| 모집을 마친 참여자 | 확정된 사람들과 수령 약속을 정하기 어려움 | 매칭된 참여자만 이용하는 채팅 |

휴대폰의 **위치 확인, 사진 선택, 현장 채팅**을 하나의 흐름으로 연결하고, 이동 중 통신이 끊겨도 작성한 모집 요청을 보관하도록 설계했습니다.

## 시연 영상

<p align="center">
  <a href="https://youtu.be/Zz1BCOYyWYc">
    <img src="https://img.youtube.com/vi/Zz1BCOYyWYc/hqdefault.jpg" alt="배고픈 자취생 시연 영상 — 클릭하면 YouTube에서 재생됩니다." width="640">
  </a>
</p>

<p align="center">
  <a href="https://youtu.be/Zz1BCOYyWYc"><strong>▶ YouTube에서 시연 영상 보기</strong></a>
</p>

## 주요 화면

<table>
  <thead>
    <tr>
      <th width="33%">회원가입</th>
      <th width="33%">주변 모집</th>
      <th width="33%">모집 만들기</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="center"><img src="docs/images/readme/signup.png" alt="이메일·비밀번호·비밀번호 확인을 입력하는 회원가입 화면" width="240"></td>
      <td align="center"><img src="docs/images/readme/nearby.png" alt="한성대학교 정문 기준 반경과 상품 카드를 보여 주는 주변 모집 화면" width="240"></td>
      <td align="center"><img src="docs/images/readme/create.png" alt="제품·조건·장소의 세 단계로 구성된 모집 작성 화면" width="240"></td>
    </tr>
    <tr>
      <th>모집 상세</th>
      <th>매칭 완료</th>
      <th>참여자 채팅</th>
    </tr>
    <tr>
      <td align="center"><img src="docs/images/readme/detail.png" alt="가격·수량·목표 인원·마감·수령 장소를 확인하는 모집 상세 화면" width="240"></td>
      <td align="center"><img src="docs/images/readme/matched.png" alt="정원이 채워진 뒤 참여자 채팅으로 이동하는 매칭 완료 화면" width="240"></td>
      <td align="center"><img src="docs/images/readme/chat.png" alt="매칭된 참여자끼리 수령 약속을 정하는 채팅 화면" width="240"></td>
    </tr>
  </tbody>
</table>

화면 이미지는 테스트용 모집과 대화를 사용했습니다. 시스템 다크 모드와 글자 크기 확대도 지원합니다.

## 주요 기능

| 기능 | 구현 내용 |
| --- | --- |
| 회원가입·로그인 | 이메일·비밀번호 회원가입, 비밀번호 확인, 중복 이메일·잘못된 비밀번호 안내, Firebase 로그인 세션 복원 |
| 위치 기반 탐색 | 현재 위치 또는 한성대학교 정문을 기준으로 500m·1km·2km 탐색, 사진·가격·거리·인원·마감 표시 |
| 모집 등록 | 제품 → 조건 → 장소의 3단계 작성, 사진 업로드, 입력 유지, 목표 인원·미래 마감·서비스 지역 검사 |
| 참여·취소·매칭 | 참여 전 확인, 계정당 한 자리, 모집 중 참여 취소, 정원 충족 시 매칭, 마감 미충족 시 취소 |
| 내 모집 | 내가 연 모집과 참여한 모집을 상태별로 확인, 주변 검색 반경과 독립적으로 개인 목록 유지 |
| 참여자 채팅 | 매칭된 참여자만 조회·전송, 새 메시지 증분 조회, 이전 대화 30개씩 불러오기 |
| 오프라인 모집 등록 | 요청과 사진을 기기에 저장, 전송 대기 표시, 앱 실행·복귀·연결 복구 후 같은 ID로 자동 전송 |
| 상태 갱신·알림 | 목록 30초·상세 15초·채팅 3초 주기 조회, 앱에서 확인한 모집 상태 알림 |

**서비스 지역은 한성대학교 정문 기준 직선거리 2km 이내입니다.** 일반 참여자는 모집 중일 때만 참여를 취소할 수 있으며, 모집자 본인과 매칭 완료 후에는 취소할 수 없습니다.

> 매칭 완료는 모집 정원이 채워졌다는 뜻입니다. 예상 1인 비용은 모집자가 입력하는 참고 금액이며, 구매·결제·정산·배송은 앱의 처리 범위에 포함하지 않습니다.

### 오프라인 등록 흐름

```text
연결 끊김 → 모집 작성·등록 → 원문과 사진을 기기에 보관 → 전송 대기
연결 복구 → 기존 요청 ID로 서버 결과 확인 → 없으면 전송 → 등록 완료
```

서버 저장을 확인하기 전에는 등록 완료로 표시하지 않습니다. 요청 ID를 유지해 재시도로 같은 모집이 중복 생성되는 것을 막고, 계정별로 대기 요청을 분리합니다. 자동 전송은 앱이 활성 상태일 때 동작하며, 종료한 동안 남은 요청은 앱을 다시 열면 이어서 처리합니다. 자세한 계약은 [오프라인 등록 문서](docs/offline.md)에 정리했습니다.

## 기술 구성과 설계

| 영역 | 기술 | 사용 목적 |
| --- | --- | --- |
| 앱 | Flutter · Dart | 기능별 화면 구성, 공통 테마, Android 앱 개발 |
| 인증 | Firebase Authentication | 이메일·비밀번호 회원가입과 로그인 세션 관리 |
| 서버 | Cloud Functions · Node.js 22 | 인증·권한·입력 검증, 참여·취소·매칭 처리 |
| 데이터 | Cloud Firestore | 모집·참여자·채팅 저장, 트랜잭션으로 정원 관리 |
| 사진 | Cloud Storage · image_picker | 기기 사진 선택과 사용자별 업로드 |
| 위치·지도 | geolocator · flutter_map · OpenStreetMap | 위치 확인, 반경 탐색, 수령 장소 선택 |
| 오프라인 | path_provider · connectivity_plus | 등록 요청·사진 파일 보관, 연결 복구 감지 |
| 품질 관리 | Flutter Test · Node Test Runner · GitHub Actions | 저장소·화면·서버 규칙 검사와 CI |

### 아키텍처

```mermaid
flowchart TB
    subgraph App["Flutter 앱"]
        UI["화면"] --> Repo["RecruitmentRepository"]
        Repo --> Demo["DemoRepository<br/>메모리 데이터"]
        Repo --> Live["FirebaseRepository"]
        Outbox["등록 전송 대기함<br/>원문 · 사진 · requestId"] --> Live
    end
    Live --> Auth["Firebase Authentication"]
    Live --> Storage["Cloud Storage<br/>제품 사진"]
    Live --> Callable["Callable Functions<br/>인증 · 권한 · 상태 검증"]
    Callable --> DB[("Cloud Firestore<br/>모집 · 참여 · 채팅")]

    classDef client fill:#F3F7EC,stroke:#234E3A,color:#173F2F
    classDef backend fill:#E9F3D1,stroke:#668936,color:#173F2F
    class UI,Repo,Demo,Live,Outbox client
    class Auth,Storage,Callable,DB backend
```

화면은 Repository 인터페이스로 데이터에 접근합니다. 기본 메모리 저장소와 Firebase 저장소를 분리해 화면 테스트와 서버 연동을 같은 사용자 흐름으로 확인할 수 있습니다.

### 구현하면서 해결한 문제

| 문제 | 적용한 방식 |
| --- | --- |
| 마지막 자리에 여러 사용자가 동시에 참여 | 서버 시각·정원·권한을 Firestore 트랜잭션 안에서 다시 확인 |
| 등록은 됐지만 응답을 받지 못해 중복 생성될 위험 | `uid_requestId`로 기존 결과를 먼저 조회하고 같은 요청 ID로 재시도 |
| 주변 반경을 줄이면 내 참여 목록도 사라지는 문제 | 서비스 지역 전체 조회와 주변 화면의 반경 필터를 분리 |
| 채팅을 매번 전체 조회하는 비용과 이전 대화 누락 | 새 메시지 증분 조회, 커서 기반 이전 대화 조회, ID 중복 제거 |

Firestore 클라이언트 직접 접근은 보안 규칙으로 차단하고, Callable 함수에서 인증 사용자와 권한을 검사합니다. 데이터 구조와 API는 [아키텍처](docs/architecture.md), [API 명세](docs/api/README.md)에서 확인할 수 있습니다.

## 실행 방법

### 개발 환경

- Flutter **3.47.7** · Dart **3.13.5**
- Android Studio, Android SDK, Android 에뮬레이터 또는 실제 Android 기기
- 서버 실행 시 Node.js **22**, Firebase Emulator Suite 실행 시 Java **21**

Android Studio에서는 `android/` 하위 폴더가 아닌 **프로젝트 루트**를 엽니다.

### 1. 앱 화면 실행

```bash
git clone https://github.com/sasiljangnan2/Android_Project.git
cd Android_Project
flutter pub get
flutter run
```

기본 실행은 메모리 모드입니다. 로그인 화면에서 **바로 시작하기**를 누르거나 **회원가입**으로 계정을 만들어 화면 흐름을 확인할 수 있습니다. 계정·모집·채팅은 프로세스를 종료하면 초기화됩니다.

### 2. 로컬 Firebase로 실행

서버 저장과 오프라인 자동 전송을 확인하려면 Firebase 모드로 실행합니다. 실제 클라우드 프로젝트 없이 로컬 에뮬레이터를 사용할 수 있습니다.

프로젝트 루트의 첫 번째 터미널에서 실행합니다. 아래 환경변수 설정은 **PowerShell 기준**입니다.

```powershell
npm --prefix functions ci
$env:GATE_LAT = '37.58323278825486'
$env:GATE_LNG = '127.01038751364028'
npx firebase-tools emulators:start --only auth,firestore,functions,storage --project demo-hungry-student
```

두 번째 터미널에서 Android 에뮬레이터를 선택해 앱을 실행합니다.

```bash
flutter run --dart-define-from-file=config/firebase.emulator.example.json
```

예제 설정은 `demo-hungry-student` 로컬 프로젝트용 테스트 값입니다. Android 에뮬레이터에서는 호스트 PC의 `10.0.2.2`로 연결합니다. 로컬 서버를 종료하면 데이터가 초기화될 수 있으므로 지속 보관이 필요하면 Emulator Suite의 내보내기·가져오기를 별도로 설정합니다.

<details>
<summary><strong>본인 Firebase 프로젝트에 연결하기</strong></summary>

1. Firebase 프로젝트에 Android 앱을 등록하고 이메일/비밀번호 인증, Firestore, Storage를 준비합니다.
2. `config/firebase.example.json`을 `config/firebase.local.json`으로 복사한 뒤 본인 앱 설정을 입력합니다.
3. `functions/.env.example`을 `functions/.env.<project-id>`로 복사하고 앱과 동일한 정문 좌표를 입력합니다.
4. [Firebase 연결 안내](docs/firebase-setup.md)에 따라 Functions와 보안 규칙을 배포한 뒤 설정을 확인하고 실행합니다.

```bash
node tools/check-firebase-config.mjs
flutter run --dart-define-from-file=config/firebase.local.json
```

로컬 설정과 서버 환경 파일은 Git에서 제외합니다. 서비스 계정 키와 비밀번호를 앱이나 저장소에 추가하지 않습니다.

</details>

## 테스트

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
npm --prefix functions test
npm --prefix functions run check
```

계정 분리, 반경 필터, 참여·취소·매칭 규칙, 응답 유실, 대기 요청 복원, 중복 전송 방지, 좁은 화면·글자 확대 등을 검사합니다. `flutter test --dart-define=CAPTURE_UI=true`로 `output/ui/`에 화면 PNG도 생성할 수 있습니다.

2026-12-07 기준 포맷 검사와 정적 분석을 통과했으며, Flutter 테스트 **42개**, Functions 테스트 **11개**를 통과했습니다.

Android와 로컬 Firebase를 연결하는 통합 검사 방법은 [검증 계획](docs/testing.md)과 [오프라인 등록](docs/offline.md)에 있습니다. **단위·위젯 테스트, 로컬 서버 통합, 실제 클라우드·기기 검증은 구분해서 기록합니다.**

## 프로젝트 구조

```text
Android_Project/
├── lib/
│   ├── core/                         # 설정, Firebase 초기화, 테마, 오류 처리
│   └── features/
│       ├── auth/presentation/        # 회원가입, 로그인, 계정 세션
│       └── recruitment/
│           ├── domain/               # 모집·대기 요청 모델
│           ├── data/                 # Repository, 파일 저장소, 전송 대기함
│           └── presentation/         # 탐색, 작성, 상세, 채팅, 내 모집
├── functions/src/                    # Callable API와 서버 도메인 규칙
├── test/                             # Flutter 단위·위젯 테스트
├── integration_test/                 # Android + 로컬 Firebase 통합 검사
├── config/                           # Firebase 실행 설정 예제
├── docs/                             # 명세, 설계, 검증과 개발 규칙
└── .github/workflows/ci.yml           # Flutter·Functions CI
```

## 팀원

**한성대학교 · 고급모바일프로그래밍 7반 · 배고픈자취생**

김준휘 · 박수아 · 이경태 · 박병우

## 다음 개발

- FCM을 통한 백그라운드 푸시 알림과 기기별 토큰 관리
- 실제 Firebase 프로젝트에서 여러 계정의 동시 참여·마감 경합·권한 검증
- 모집 검색의 지리 인덱스와 페이지네이션, 응답시간·조회 비용 측정
- 실제 Android 기기와 iOS의 위치·사진 권한, 접근성·네트워크 복구 검증

모집 수정·삭제와 후기 기능은 후속 범위입니다. 현재 구현과 검증 이력은 [구현 현황](docs/implementation-status.md)에 정리했습니다.

## 프로젝트 문서

| 문서 | 내용 |
| --- | --- |
| [최종 결과보고서](https://docs.google.com/document/d/1b8hLIY2wZRmlKNUzF5IRWB1T5RDnQktpxhPFkBQY62k/edit?usp=sharing) | 문제 정의, 기술 선정, 구현 과정과 남은 과제 |
| [UI 설계서](https://docs.google.com/presentation/d/1mNupTDLWZvoqUiunBwKmcmP0TeLJAkwTENfhS2Z127Q) | 화면 구성과 디자인 기준 |
| [요구사항](docs/specification.md) | 기능 범위와 도메인 규칙 |
| [API 명세](docs/api/README.md) | Callable 입력·응답·오류 계약 |
| [Firebase 연결](docs/firebase-setup.md) | 앱·서버 설정, 에뮬레이터와 프로젝트 연결 |
| [오프라인 등록](docs/offline.md) | 대기 요청 저장·복원·재전송과 촬영 순서 |
| [검증 계획](docs/testing.md) | 자동 검사와 통합 검증 시나리오 |
| [에셋 안내](docs/assets.md) | 글꼴 라이선스와 앱 이미지 정보 |

---

<p align="center"><strong>필요한 만큼, 가까운 이웃과.</strong><br>배고픈 자취생</p>
