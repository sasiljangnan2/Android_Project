import 'package:latlong2/latlong.dart';

class Recruitment {
  const Recruitment({
    required this.id,
    required this.product,
    required this.quantity,
    required this.price,
    required this.estimate,
    required this.target,
    required this.ownerId,
    required this.members,
    required this.deadline,
    required this.place,
    required this.point,
    required this.photo,
    required this.status,
  });
  final String id, product, quantity, ownerId, place, photo, status;
  final int price, estimate, target;
  final List<String> members;
  final DateTime deadline;
  final LatLng point;
  String get label => status == 'matched'
      ? '매칭 완료'
      : status == 'cancelled'
      ? '모집 취소'
      : '모집 중';
  factory Recruitment.fromJson(Map<String, dynamic> j) => Recruitment(
    id: j['id'] as String,
    product: j['product'] as String,
    quantity: j['quantity'] as String,
    price: (j['price'] as num).toInt(),
    estimate: (j['estimate'] as num).toInt(),
    target: (j['target'] as num).toInt(),
    ownerId: j['ownerId'] as String,
    members: List<String>.from(j['members'] as List),
    deadline: DateTime.parse(j['deadline'] as String),
    place: j['place'] as String,
    point: LatLng((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble()),
    photo: j['photo'] as String,
    status: j['status'] as String,
  );
}

class ChatMessage {
  const ChatMessage(this.uid, this.text, this.at, {this.id = ''});

  /// Server document ID. Together with [at] it forms the paging cursor.
  final String id;
  final String uid, text;
  final DateTime at;

  /// Stable identity for de-duplicating overlapping polls.
  String get key => id.isNotEmpty ? id : '$uid@${at.microsecondsSinceEpoch}';
}

/// Total order shared with the server: (at, id).
int compareMessages(ChatMessage a, ChatMessage b) {
  final byTime = a.at.compareTo(b.at);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}

/// Union of two message lists without duplicates, oldest first.
List<ChatMessage> mergeMessages(
  Iterable<ChatMessage> a,
  Iterable<ChatMessage> b,
) {
  final byKey = {for (final m in a) m.key: m, for (final m in b) m.key: m};
  return byKey.values.toList()..sort(compareMessages);
}
