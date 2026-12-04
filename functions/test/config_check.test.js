const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {pathToFileURL} = require('node:url');

async function loadChecker() {
  const fileUrl = pathToFileURL(
    path.resolve(__dirname, '../../tools/check-firebase-config.mjs'),
  );
  return import(fileUrl.href);
}

test('유효한 앱 설정과 일치하는 서버 .env 검증 통과', async () => {
  const {validateFirebaseSetup} = await loadChecker();
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'hs-cfg-'));
  try {
    const appConfigPath = path.join(dir, 'firebase.local.json');
    const functionsDir = path.join(dir, 'functions');
    fs.mkdirSync(functionsDir);
    fs.writeFileSync(
      appConfigPath,
      JSON.stringify({
        USE_FIREBASE: true,
        FIREBASE_API_KEY: 'test-api-key',
        FIREBASE_APP_ID: '1:123:android:abc',
        FIREBASE_MESSAGING_SENDER_ID: '123',
        FIREBASE_PROJECT_ID: 'hungry-student-test',
        FIREBASE_STORAGE_BUCKET: 'hungry-student-test.firebasestorage.app',
        GATE_NAME: '한성대학교 정문',
        GATE_LAT: '37.58323278825486',
        GATE_LNG: '127.01038751364028',
      }),
    );
    fs.writeFileSync(
      path.join(functionsDir, '.env.hungry-student-test'),
      'GATE_LAT=37.58323278825486\nGATE_LNG=127.01038751364028\n',
    );
    const result = validateFirebaseSetup({appConfigPath, functionsDir});
    assert.equal(result.ok, true);
    assert.equal(result.projectId, 'hungry-student-test');
  } finally {
    fs.rmSync(dir, {recursive: true, force: true});
  }
});

test('USE_FIREBASE=false·부분 누락·좌표 불일치·잘못된 에뮬레이터 호스트 차단', async () => {
  const {validateAppConfig, validateServerEnv, parseEnvContent} = await loadChecker();

  const partial = validateAppConfig({
    USE_FIREBASE: false,
    FIREBASE_PROJECT_ID: 'my-secret-proj',
    GATE_LAT: '37.5832',
    GATE_LNG: '127.0103',
    FIREBASE_EMULATOR_HOST: 'http://127.0.0.1',
  });
  assert.equal(partial.ok, false);
  assert.ok(partial.errors.some(e => e.includes('USE_FIREBASE')));
  assert.ok(partial.errors.some(e => e.includes('FIREBASE_API_KEY')));
  assert.ok(partial.errors.some(e => e.includes('FIREBASE_EMULATOR_HOST')));
  assert.equal(partial.errors.some(e => e.includes('my-secret-proj')), false);

  const env = parseEnvContent('# comment\nGATE_LAT="37.5000"\nGATE_LNG=\'127.0103\'\n');
  const mismatch = validateServerEnv(env, {lat: 37.5832, lng: 127.0103});
  assert.equal(mismatch.ok, false);
  assert.ok(mismatch.errors.some(e => e.includes('일치하지 않습니다')));
});

test('appOnly 모드는 서버 .env 없이도 앱 설정만 검사한다', async () => {
  const {validateFirebaseSetup} = await loadChecker();
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'hs-app-only-'));
  try {
    const appConfigPath = path.join(dir, 'firebase.local.json');
    const functionsDir = path.join(dir, 'functions');
    fs.mkdirSync(functionsDir);
    fs.writeFileSync(
      appConfigPath,
      JSON.stringify({
        USE_FIREBASE: true,
        FIREBASE_API_KEY: 'test-api-key',
        FIREBASE_APP_ID: '1:123:android:abc',
        FIREBASE_MESSAGING_SENDER_ID: '123',
        FIREBASE_PROJECT_ID: 'hungry-student-test',
        FIREBASE_STORAGE_BUCKET: 'hungry-student-test.firebasestorage.app',
        GATE_LAT: '37.58323278825486',
        GATE_LNG: '127.01038751364028',
      }),
    );
    const full = validateFirebaseSetup({appConfigPath, functionsDir, appOnly: false});
    assert.equal(full.ok, false);
    const appOnly = validateFirebaseSetup({appConfigPath, functionsDir, appOnly: true});
    assert.equal(appOnly.ok, true);
  } finally {
    fs.rmSync(dir, {recursive: true, force: true});
  }
});
