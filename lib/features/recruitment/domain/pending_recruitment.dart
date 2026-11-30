import 'dart:typed_data';

enum PendingRecruitmentState { waiting, needsAttention }

/// A frozen creation request. Retries must keep both its ID and original data.
class PendingRecruitment {
  PendingRecruitment({
    required this.uid,
    required this.requestId,
    required Map<String, dynamic> data,
    required Uint8List photo,
    required this.savedAt,
    this.state = PendingRecruitmentState.waiting,
    this.message,
    this.canDiscard = false,
  }) : data = Map.unmodifiable(data),
       photo = Uint8List.fromList(photo).asUnmodifiableView();

  final String uid, requestId;
  final Map<String, dynamic> data;
  final Uint8List photo;
  final DateTime savedAt;
  final PendingRecruitmentState state;
  final String? message;
  final bool canDiscard;

  String get recruitmentId => '${uid}_$requestId';
  String get product => data['product'] as String;
  DateTime get deadline => DateTime.parse(data['deadline'] as String);

  PendingRecruitment attention(String reason, {required bool canDiscard}) =>
      PendingRecruitment(
        uid: uid,
        requestId: requestId,
        data: data,
        photo: photo,
        savedAt: savedAt,
        state: PendingRecruitmentState.needsAttention,
        message: reason,
        canDiscard: canDiscard,
      );
}
