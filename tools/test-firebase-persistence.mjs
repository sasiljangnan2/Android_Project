import assert from 'node:assert/strict';

// Local Firebase Emulators integration check for account persistence,
// multi-account data sharing, Firestore direct access denial, and Storage rules.
// Never accept production hosts or print tokens/passwords.
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST;
const storageHost = process.env.FIREBASE_STORAGE_EMULATOR_HOST;
const functionsHost = process.env.FIREBASE_FUNCTIONS_EMULATOR_HOST ?? '127.0.0.1:5001';
const projectId = process.env.GCLOUD_PROJECT ?? process.env.FIREBASE_PROJECT_ID ?? 'demo-hungry-student';
const region = 'asia-northeast3';

function assertLocalHost(name, host) {
  assert.ok(
    host && /^(127\.0\.0\.1|localhost):\d+$/.test(host),
    `Start this script via Firebase emulators:exec (missing/invalid ${name}).`,
  );
}

assertLocalHost('FIREBASE_AUTH_EMULATOR_HOST', authHost);
assertLocalHost('FIRESTORE_EMULATOR_HOST', firestoreHost);
assertLocalHost('FIREBASE_STORAGE_EMULATOR_HOST', storageHost);
assertLocalHost('FIREBASE_FUNCTIONS_EMULATOR_HOST', functionsHost);

const gateLat = Number(process.env.GATE_LAT ?? '37.58323278825486');
const gateLng = Number(process.env.GATE_LNG ?? '127.01038751364028');
assert.ok(Number.isFinite(gateLat) && Number.isFinite(gateLng), 'Valid GATE_LAT/GATE_LNG required.');

async function authRequest(method, payload) {
  const response = await fetch(
    `http://${authHost}/identitytoolkit.googleapis.com/v1/accounts:${method}?key=local-test-key`,
    {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify(payload),
    },
  );
  return {ok: response.ok, status: response.status, body: await response.json()};
}

async function callFunction(name, data, idToken = null) {
  const headers = {'Content-Type': 'application/json'};
  if (idToken) headers.Authorization = `Bearer ${idToken}`;
  const response = await fetch(
    `http://${functionsHost}/${projectId}/${region}/${name}`,
    {
      method: 'POST',
      headers,
      body: JSON.stringify({data}),
    },
  );
  const body = await response.json().catch(() => ({}));
  return {ok: response.ok, status: response.status, body};
}

async function uploadPhoto(objectPath, bytes, contentType, idToken) {
  const bucket = process.env.FIREBASE_STORAGE_BUCKET || `${projectId}.appspot.com`;
  const url = `http://${storageHost}/v0/b/${encodeURIComponent(bucket)}/o?uploadType=media&name=${encodeURIComponent(objectPath)}`;
  const response = await fetch(url, {
    method: 'POST',
    headers: {
      'Content-Type': contentType,
      Authorization: `Bearer ${idToken}`,
    },
    body: bytes,
  });
  return {ok: response.ok, status: response.status};
}

const stamp = Date.now();
const password = 'LocalTest123!';
const emailA = `owner-${stamp}@example.com`;
const emailB = `member-${stamp}@example.com`;
const emailC = `outsider-${stamp}@example.com`;

// 1. Account signup & re-login persistence (same UID across sessions)
const signedUpA = await authRequest('signUp', {email: emailA, password, returnSecureToken: true});
assert.equal(signedUpA.ok, true, 'Account A signup failed');
const reloginA = await authRequest('signInWithPassword', {email: emailA, password, returnSecureToken: true});
assert.equal(reloginA.ok, true, 'Account A re-login failed');
assert.equal(reloginA.body.localId, signedUpA.body.localId, 'Re-login UID must match');
const uidA = reloginA.body.localId;
const tokenA = reloginA.body.idToken;

const signedUpB = await authRequest('signUp', {email: emailB, password, returnSecureToken: true});
assert.equal(signedUpB.ok, true, 'Account B signup failed');
const uidB = signedUpB.body.localId;
const tokenB = signedUpB.body.idToken;
assert.notEqual(uidA, uidB, 'Distinct accounts must have distinct UIDs');

const signedUpC = await authRequest('signUp', {email: emailC, password, returnSecureToken: true});
assert.equal(signedUpC.ok, true, 'Account C signup failed');
const tokenC = signedUpC.body.idToken;

// 2. Direct client Firestore access must be denied by firestore.rules
const directFirestore = await fetch(
  `http://${firestoreHost}/v1/projects/${projectId}/databases/(default)/documents/recruitments`,
  {headers: {Authorization: `Bearer ${tokenA}`}},
);
assert.equal(directFirestore.status, 403, 'Direct client Firestore read must be denied');

// 3. Unauthenticated callable must be rejected
const unauthList = await callFunction('listRecruitments', {lat: gateLat, lng: gateLng, radius: 1000});
assert.equal(unauthList.ok, false, 'Unauthenticated callable must fail');

// 4. Storage rules: owner upload succeeds, another user uploading into owner path fails
const requestId = `req-${stamp}`;
const photoPath = `recruitmentPhotos/${uidA}/${requestId}`;
const tinyPng = Uint8Array.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
const otherUpload = await uploadPhoto(photoPath, tinyPng, 'image/png', tokenB);
assert.equal(otherUpload.ok, false, 'Non-owner Storage upload must be denied');
const ownerUpload = await uploadPhoto(photoPath, tinyPng, 'image/png', tokenA);
assert.equal(ownerUpload.ok, true, `Owner Storage upload failed (status ${ownerUpload.status})`);

// 5. Account A creates recruitment + idempotent retry returns same recruitment
const createPayload = {
  requestId,
  product: '달걀 30구 에뮬레이터 검증',
  quantity: '30구 · 1인 15구',
  price: 9000,
  estimate: 4500,
  target: 2,
  deadline: new Date(Date.now() + 3600_000).toISOString(),
  place: '한성대 정문 앞',
  lat: gateLat,
  lng: gateLng,
  photo: photoPath,
};
const created = await callFunction('createRecruitment', createPayload, tokenA);
assert.equal(created.ok, true, 'createRecruitment failed');
const recruitment = created.body.result;
assert.equal(recruitment.id, `${uidA}_${requestId}`);
assert.equal(recruitment.status, 'open');
assert.deepEqual(recruitment.members, [uidA]);

const retried = await callFunction('createRecruitment', createPayload, tokenA);
assert.equal(retried.ok, true, 'Idempotent createRecruitment retry failed');
assert.equal(retried.body.result.id, recruitment.id);

// 6. Account B (second device/account) sees Account A's recruitment via listRecruitments
const listB = await callFunction('listRecruitments', {lat: gateLat, lng: gateLng, radius: 1000}, tokenB);
assert.equal(listB.ok, true, 'listRecruitments for Account B failed');
assert.ok(
  listB.body.result.some(item => item.id === recruitment.id),
  'Account B must see recruitment saved by Account A',
);

// 7. Account B joins -> immediate match; both A and B observe persisted matched state
const joinedB = await callFunction('joinRecruitment', {id: recruitment.id}, tokenB);
assert.equal(joinedB.ok, true, 'Account B joinRecruitment failed');
assert.equal(joinedB.body.result.status, 'matched');
assert.deepEqual(joinedB.body.result.members, [uidA, uidB]);

const fetchedA = await callFunction('getRecruitment', {id: recruitment.id}, tokenA);
assert.equal(fetchedA.ok, true, 'Account A getRecruitment failed');
assert.equal(fetchedA.body.result.status, 'matched');

// 8. Chat persistence across accounts + non-member denial
const msgSent = await callFunction(
  'sendMessage',
  {id: recruitment.id, requestId: `msg-${stamp}`, text: '정문 앞에서 뵐게요!'},
  tokenA,
);
assert.equal(msgSent.ok, true, 'Account A sendMessage failed');

const msgsB = await callFunction('listMessages', {id: recruitment.id}, tokenB);
assert.equal(msgsB.ok, true, 'Account B listMessages failed');
assert.equal(msgsB.body.result.length, 1);
assert.equal(msgsB.body.result[0].text, '정문 앞에서 뵐게요!');

const msgsC = await callFunction('listMessages', {id: recruitment.id}, tokenC);
assert.equal(msgsC.ok, false, 'Non-member chat read must be denied');

console.log('PASS: Firebase emulator account persistence, multi-account sharing, rules, and chat authorization.');
