import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../domain/pending_recruitment.dart';
import 'pending_store.dart';

/// One atomically replaced file per request, including its original photo bytes.
class FilePendingRecruitmentStore implements PendingRecruitmentStore {
  FilePendingRecruitmentStore(this.directory);
  final Future<Directory> Function() directory;

  Future<Directory> _account(String uid) async {
    final root = await directory();
    final key = sha256.convert(utf8.encode(uid));
    return Directory('${root.path}/recruitment_outbox_v1/$key');
  }

  Future<File> _file(PendingRecruitment request) async {
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,100}$').hasMatch(request.requestId)) {
      throw StateError('등록 요청 ID를 확인해 주세요.');
    }
    final account = await _account(request.uid);
    return File('${account.path}/${request.requestId}.json');
  }

  @override
  Future<List<PendingRecruitment>> read(String uid) async {
    final account = await _account(uid);
    if (!await account.exists()) return [];
    final requests = <PendingRecruitment>[];
    await for (final file in account.list(followLinks: false)) {
      if (file is! File || !file.path.endsWith('.json')) continue;
      // Corrupt files are preserved and reported, never silently discarded.
      try {
        if (await file.length() > 8 * 1024 * 1024) {
          throw const FormatException();
        }
        final json =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        if (json['version'] != 1 || json['uid'] != uid) {
          throw const FormatException();
        }
        final data = Map<String, dynamic>.from(json['data'] as Map);
        for (final key in ['product', 'quantity', 'place', 'deadline']) {
          if (data[key] is! String) throw const FormatException();
        }
        for (final key in ['price', 'estimate', 'target']) {
          if (data[key] is! int) throw const FormatException();
        }
        if (data['lat'] is! num || data['lng'] is! num) {
          throw const FormatException();
        }
        DateTime.parse(data['deadline'] as String);
        final photo = base64Decode(json['photo'] as String);
        if (photo.isEmpty || photo.length > 5 * 1024 * 1024) {
          throw const FormatException();
        }
        final request = PendingRecruitment(
          uid: uid,
          requestId: json['requestId'] as String,
          data: data,
          photo: photo,
          savedAt: DateTime.parse(json['savedAt'] as String),
          state: PendingRecruitmentState.values.byName(json['state'] as String),
          message: json['message'] as String?,
          canDiscard: json['canDiscard'] as bool,
        );
        if ((await _file(request)).path != file.path) {
          // Directory.list can use native separators; compare absolute URIs.
          if ((await _file(request)).absolute.uri != file.absolute.uri) {
            throw const FormatException();
          }
        }
        requests.add(request);
      } catch (_) {
        throw StateError('전송 대기함을 읽지 못했어요. 저장된 요청은 지우지 않았어요.');
      }
    }
    return requests..sort((a, b) => a.savedAt.compareTo(b.savedAt));
  }

  @override
  Future<void> write(PendingRecruitment request) async {
    final file = await _file(request);
    await file.parent.create(recursive: true);
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(
      jsonEncode({
        'version': 1,
        'uid': request.uid,
        'requestId': request.requestId,
        'data': request.data,
        'photo': base64Encode(request.photo),
        'savedAt': request.savedAt.toUtc().toIso8601String(),
        'state': request.state.name,
        'message': request.message,
        'canDiscard': request.canDiscard,
      }),
      flush: true,
    );
    await temporary.rename(file.path);
  }

  @override
  Future<void> delete(PendingRecruitment request) async {
    final file = await _file(request);
    final temporary = File('${file.path}.tmp');
    if (await temporary.exists()) await temporary.delete();
    if (await file.exists()) await file.delete();
  }
}
