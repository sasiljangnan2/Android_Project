import '../domain/pending_recruitment.dart';

abstract interface class PendingRecruitmentStore {
  Future<List<PendingRecruitment>> read(String uid);
  Future<void> write(PendingRecruitment request);
  Future<void> delete(PendingRecruitment request);
}
