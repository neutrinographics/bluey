import 'package:bluey/bluey.dart';
import 'package:get_it/get_it.dart';

import '../domain/scan_sharing_repository.dart';
import '../infrastructure/bluey_scan_sharing_repository.dart';

void registerScanSharingDependencies(GetIt getIt) {
  getIt.registerLazySingleton<ScanSharingRepository>(
    () => BlueyScanSharingRepository(getIt<Bluey>()),
  );
}
