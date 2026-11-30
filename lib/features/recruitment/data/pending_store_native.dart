import 'package:path_provider/path_provider.dart';

import 'file_pending_store.dart';
import 'pending_store.dart';

PendingRecruitmentStore? createPendingRecruitmentStore() =>
    FilePendingRecruitmentStore(getApplicationSupportDirectory);
