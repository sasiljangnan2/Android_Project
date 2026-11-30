import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_config.dart';

String friendlyError(Object error) {
  if (error is FirebaseConfigException) return error.message;
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'email-already-in-use' => '이미 가입한 이메일이에요. 로그인해 주세요.',
      'invalid-email' => '이메일 형식을 확인해 주세요.',
      'weak-password' => '비밀번호가 너무 쉬워요. 6자 이상으로 입력해 주세요.',
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => '이메일 또는 비밀번호를 확인해 주세요.',
      'too-many-requests' => '요청이 많아요. 잠시 후 다시 시도해 주세요.',
      'network-request-failed' => '네트워크에 연결한 후 다시 시도해 주세요.',
      'operation-not-allowed' => '이메일 회원가입 설정을 확인해 주세요.',
      'user-disabled' => '이용이 중지된 계정이에요.',
      _ => '계정 처리를 완료하지 못했어요. 연결 상태를 확인해 주세요.',
    };
  }
  if (error is FirebaseFunctionsException) {
    return switch (error.code) {
      'unavailable' ||
      'deadline-exceeded' ||
      'cancelled' => '네트워크 연결을 확인한 후 다시 시도해 주세요.',
      'unauthenticated' => '같은 계정으로 다시 로그인한 뒤 확인해 주세요.',
      'resource-exhausted' => '요청이 많아요. 잠시 후 다시 확인해 주세요.',
      'invalid-argument' ||
      'failed-precondition' ||
      'permission-denied' ||
      'not-found' ||
      'already-exists' => error.message ?? '처리하지 못했어요. 최신 상태를 다시 확인해 주세요.',
      _ => '처리 결과를 확인하지 못했어요. 잠시 후 다시 확인해 주세요.',
    };
  }
  if (error is FirebaseException) {
    return switch (error.code) {
      'unauthenticated' => '로그인이 필요해요. 다시 로그인해 주세요.',
      'unauthorized' => '사진 업로드 권한이나 크기(5MB 이하 이미지)를 확인해 주세요.',
      'object-not-found' => '저장된 사진을 찾지 못했어요. 다시 시도해 주세요.',
      'quota-exceeded' => '저장 공간 한도를 초과했어요. 잠시 후 다시 시도해 주세요.',
      'canceled' => '사진 전송이 취소되었어요. 다시 시도해 주세요.',
      'retry-limit-exceeded' => '사진 전송 시간이 초과되었어요. 연결을 확인해 주세요.',
      _ => '서버 저장소를 처리하지 못했어요. 연결 상태를 확인해 주세요.',
    };
  }
  if (error is TimeoutException) return '응답을 확인하지 못했어요. 연결 후 결과를 다시 확인해 주세요.';
  if (error is StateError) return error.message.toString();
  return '연결을 확인한 후 다시 시도해 주세요.';
}

bool isMissing(Object error) =>
    error is FirebaseFunctionsException && error.code == 'not-found' ||
    error is StateError && error.message.toString().contains('찾을 수 없');
bool isDefiniteRejection(Object error) =>
    error is StateError ||
    error is FirebaseConfigException ||
    error is FirebaseFunctionsException &&
        const {
          'invalid-argument',
          'failed-precondition',
          'permission-denied',
          'unauthenticated',
          'not-found',
          'already-exists',
        }.contains(error.code) ||
    error is FirebaseException &&
        error is! FirebaseFunctionsException &&
        const {
          'unauthorized',
          'unauthenticated',
          'invalid-argument',
          'object-not-found',
          'canceled',
          'quota-exceeded',
        }.contains(error.code);
