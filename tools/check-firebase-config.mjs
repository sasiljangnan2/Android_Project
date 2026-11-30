import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';

const REQUIRED_FIREBASE_KEYS = [
  'FIREBASE_API_KEY',
  'FIREBASE_APP_ID',
  'FIREBASE_MESSAGING_SENDER_ID',
  'FIREBASE_PROJECT_ID',
  'FIREBASE_STORAGE_BUCKET',
];

function isValidCoordinate(lat, lng) {
  return Number.isFinite(lat) && Number.isFinite(lng) && Math.abs(lat) <= 90 && Math.abs(lng) <= 180;
}

function asTrimmedString(value) {
  if (typeof value === 'string') return value.trim();
  if (typeof value === 'number' && Number.isFinite(value)) return String(value);
  return '';
}

export function parseEnvContent(content) {
  const result = {};
  for (const rawLine of content.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq <= 0) continue;
    const key = line.slice(0, eq).trim();
    let value = line.slice(eq + 1).trim();
    if (
      (value.startsWith('"') && value.endsWith('"')) ||
      (value.startsWith("'") && value.endsWith("'"))
    ) {
      value = value.slice(1, -1).trim();
    }
    result[key] = value;
  }
  return result;
}

export function validateAppConfig(config) {
  const errors = [];
  if (!config || typeof config !== 'object' || Array.isArray(config)) {
    return {ok: false, errors: ['설정 파일은 JSON 객체여야 합니다.']};
  }
  if (config.USE_FIREBASE !== true) {
    errors.push('USE_FIREBASE는 true로 설정해야 합니다.');
  }
  const hasAnyFirebaseKey = [
    ...REQUIRED_FIREBASE_KEYS,
    'FIREBASE_AUTH_DOMAIN',
  ].some(key => asTrimmedString(config[key]).length > 0);

  if (hasAnyFirebaseKey) {
    const missing = REQUIRED_FIREBASE_KEYS.filter(
      key => asTrimmedString(config[key]).length === 0,
    );
    if (missing.length > 0) {
      errors.push(`필수 Firebase 키가 누락되었습니다: ${missing.join(', ')}`);
    }
  } else {
    errors.push(`필수 Firebase 키가 비어 있습니다: ${REQUIRED_FIREBASE_KEYS.join(', ')}`);
  }

  const latText = asTrimmedString(config.GATE_LAT);
  const lngText = asTrimmedString(config.GATE_LNG);
  if (!latText || !lngText) {
    errors.push('실제 대학 정문 좌표 GATE_LAT / GATE_LNG를 입력하세요.');
  } else {
    const lat = Number(latText);
    const lng = Number(lngText);
    if (!isValidCoordinate(lat, lng)) {
      errors.push('GATE_LAT / GATE_LNG 좌표 범위를 확인하세요.');
    }
  }

  if (config.FIREBASE_EMULATOR_HOST !== undefined) {
    const host = asTrimmedString(config.FIREBASE_EMULATOR_HOST);
    if (host && (/\s/.test(host) || host.includes('://'))) {
      errors.push('FIREBASE_EMULATOR_HOST에는 호스트명이나 IP만 입력하세요.');
    }
  }

  return {
    ok: errors.length === 0,
    errors,
    projectId: asTrimmedString(config.FIREBASE_PROJECT_ID),
    gate: latText && lngText ? {lat: Number(latText), lng: Number(lngText)} : null,
  };
}

export function validateServerEnv(env, expectedGate = null) {
  const errors = [];
  const latText = asTrimmedString(env?.GATE_LAT);
  const lngText = asTrimmedString(env?.GATE_LNG);
  if (!latText || !lngText) {
    errors.push('서버 .env에 GATE_LAT / GATE_LNG를 입력하세요.');
    return {ok: false, errors, gate: null};
  }
  const lat = Number(latText);
  const lng = Number(lngText);
  if (!isValidCoordinate(lat, lng)) {
    errors.push('서버 .env의 GATE_LAT / GATE_LNG 좌표 범위를 확인하세요.');
    return {ok: false, errors, gate: null};
  }
  if (
    expectedGate &&
    isValidCoordinate(expectedGate.lat, expectedGate.lng) &&
    (Math.abs(lat - expectedGate.lat) > 1e-6 || Math.abs(lng - expectedGate.lng) > 1e-6)
  ) {
    errors.push('앱 설정과 서버 .env의 GATE_LAT / GATE_LNG 좌표가 일치하지 않습니다.');
  }
  return {ok: errors.length === 0, errors, gate: {lat, lng}};
}

export function validateFirebaseSetup({
  appConfigPath,
  functionsDir,
  appOnly = false,
}) {
  const errors = [];
  if (!fs.existsSync(appConfigPath)) {
    return {
      ok: false,
      errors: [`앱 설정 파일이 없습니다: ${appConfigPath} (config/firebase.example.json을 복사해 작성하세요.)`],
    };
  }
  let parsed;
  try {
    parsed = JSON.parse(fs.readFileSync(appConfigPath, 'utf8'));
  } catch {
    return {ok: false, errors: [`JSON 형식을 읽을 수 없습니다: ${appConfigPath}`]};
  }
  const appResult = validateAppConfig(parsed);
  errors.push(...appResult.errors);

  let envPath = null;
  if (!appOnly && appResult.projectId) {
    envPath = path.join(functionsDir, `.env.${appResult.projectId}`);
    if (!fs.existsSync(envPath)) {
      errors.push(
        `서버 환경 파일이 없습니다: ${envPath} (functions/.env.example을 복사해 작성하세요.)`,
      );
    } else {
      const env = parseEnvContent(fs.readFileSync(envPath, 'utf8'));
      const serverResult = validateServerEnv(env, appResult.gate);
      errors.push(...serverResult.errors);
    }
  }

  return {
    ok: errors.length === 0,
    errors,
    projectId: appResult.projectId,
    envPath,
  };
}

function runCli() {
  const args = process.argv.slice(2);
  const appOnly = args.includes('--app-only');
  const positional = args.filter(a => !a.startsWith('--'));
  const rootDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
  const appConfigPath = path.resolve(
    rootDir,
    positional[0] ?? 'config/firebase.local.json',
  );
  const functionsDir = path.join(rootDir, 'functions');
  const result = validateFirebaseSetup({appConfigPath, functionsDir, appOnly});
  if (!result.ok) {
    for (const error of result.errors) {
      console.error(`FAIL: ${error}`);
    }
    process.exit(1);
  }
  console.log(
    appOnly
      ? `PASS: Firebase 앱 설정 확인 완료 (projectId=${result.projectId}).`
      : `PASS: Firebase 앱·서버 설정 및 정문 좌표 일치 확인 완료 (projectId=${result.projectId}).`,
  );
}

const isDirectExecution =
  process.argv[1] &&
  path.resolve(process.argv[1]) === path.resolve(fileURLToPath(import.meta.url));

if (isDirectExecution) {
  runCli();
}
