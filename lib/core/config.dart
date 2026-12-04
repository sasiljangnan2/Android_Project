import 'package:latlong2/latlong.dart';

import 'firebase_config.dart';

abstract final class AppConfig {
  // Hansung University's official campus map: 정문(안내실), building ID 4.
  // https://www.hansung.ac.kr/campusMap/hansung/view.do
  static const demoGate = LatLng(37.58323278825486, 127.01038751364028);
  static const live = bool.fromEnvironment('USE_FIREBASE');
  static const gateLat = String.fromEnvironment('GATE_LAT');
  static const gateLng = String.fromEnvironment('GATE_LNG');
  static const gateName = String.fromEnvironment(
    'GATE_NAME',
    defaultValue: '한성대학교 정문',
  );
  static LatLng get gate =>
      FirebaseEnvironment.fromEnvironment().resolveGate(fallbackGate: demoGate);
}

double meters(LatLng a, LatLng b) =>
    const Distance().as(LengthUnit.Meter, a, b);
String won(int n) =>
    '${n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}원';
String localTime(DateTime d) =>
    '${d.toLocal().month}/${d.toLocal().day} ${d.toLocal().hour.toString().padLeft(2, '0')}:${d.toLocal().minute.toString().padLeft(2, '0')}';
