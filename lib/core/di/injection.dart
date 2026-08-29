import 'package:get_it/get_it.dart';

import 'package:henji/core/lifecycle/idle_lock_timer.dart';
import 'package:henji/core/security/security_service.dart';
import 'package:henji/core/sync/backup_archive_service.dart';
import 'package:henji/core/sync/cloud_sync_provider.dart';
import 'package:henji/core/sync/sync_manager.dart';
import 'package:henji/core/theme/paper_theme_manager.dart';
import 'package:henji/core/utils/image_encoder.dart';
import 'package:henji/data/datasources/cloud/google_drive_sync_provider.dart';
import 'package:henji/data/datasources/local/database_helper.dart';
import 'package:henji/data/repositories/diary_repository_impl.dart';
import 'package:henji/data/repositories/sync_repository_impl.dart';
import 'package:henji/domain/repositories/i_diary_repository.dart';
import 'package:henji/domain/repositories/i_sync_repository.dart';
import 'package:henji/domain/usecases/encrypt_and_backup_usecase.dart';
import 'package:henji/domain/usecases/queries/query_diaries_usecase.dart';
import 'package:henji/domain/usecases/queries/save_diary_usecase.dart';
import 'package:henji/domain/usecases/queries/rollback_version_usecase.dart';
import 'package:henji/domain/usecases/restore_backup_usecase.dart';
import 'package:henji/domain/usecases/security_usecases.dart';

/// 全局 get_it 容器。
final GetIt getIt = GetIt.instance;

/// 依赖注入初始化（分层单向注册：datasource → repository → usecase → core）。
///
/// 扩展新云盘示例（如 WebDAV）：
/// ```dart
/// getIt<SyncProviderRegistry>().register(
///   'webdav', (config) => WebDavSyncProvider(config),
/// );
/// ```
Future<void> configureDependencies() async {
  // ---------- core / infrastructure ----------
  final securityService = SecurityService();
  getIt.registerSingleton<SecurityService>(securityService);
  getIt.registerSingleton<PaperThemeManager>(PaperThemeManager());
  getIt.registerSingleton<ImageEncoder>(ImageEncoder());
  getIt.registerLazySingleton<IdleLockTimer>(() => IdleLockTimer());

  final databaseHelper = DatabaseHelper(securityService: securityService);
  getIt.registerSingleton<DatabaseHelper>(databaseHelper);

  // ---------- sync：抽象注册，业务只依赖 CloudSyncProvider ----------
  final archiveService = BackupArchiveService(securityService: securityService);
  getIt.registerSingleton<BackupArchiveService>(archiveService);

  final registry = SyncProviderRegistry();
  // v1.0 落地：Google Drive。未来热插拔 WebDAV/OneDrive/iCloud 仅在此追加。
  registry.register<GoogleDriveSyncProvider>(
    GoogleDriveSyncProvider.providerIdStatic,
    (config) => GoogleDriveSyncProvider(
      deviceId: config['deviceId'] as String? ?? 'unknown-device',
      appVersion: config['appVersion'] as String? ?? '1.0.0',
    ),
  );
  getIt.registerSingleton<SyncProviderRegistry>(registry);

  final googleDrive = registry.create<GoogleDriveSyncProvider>(
    GoogleDriveSyncProvider.providerIdStatic,
    {'deviceId': 'flutter-device'},
  );

  final syncManager = SyncManager(
    databaseHelper: databaseHelper,
    archiveService: archiveService,
    provider: googleDrive,
  );
  getIt.registerSingleton<SyncManager>(syncManager);

  // ---------- repositories ----------
  final IDiaryRepository diaryRepository =
      DiaryRepositoryImpl(databaseHelper: databaseHelper);
  getIt.registerSingleton<IDiaryRepository>(diaryRepository);
  // 具体类型一并注册：编辑器/详情页需要 newDraft 等实现层工厂
  getIt.registerSingleton<DiaryRepositoryImpl>(
      diaryRepository as DiaryRepositoryImpl);

  final ISyncRepository syncRepository = SyncRepositoryImpl(
    syncManager: syncManager,
    securityService: securityService,
    databaseHelper: databaseHelper,
  );
  getIt.registerSingleton<ISyncRepository>(syncRepository);

  // ---------- use cases ----------
  getIt.registerFactory(() => SaveDiaryUseCase(diaryRepository));
  getIt.registerFactory(() => QueryDiariesUseCase(diaryRepository));
  getIt.registerFactory(() => RollbackVersionUseCase(diaryRepository));
  getIt.registerFactory(() => EncryptAndBackupUseCase(syncRepository));
  getIt.registerFactory(() => RestoreBackupUseCase(syncRepository));
  getIt.registerFactory(
    () => SetupMasterPasswordUseCase(securityService),
  );
  getIt.registerFactory(() => UnlockAppUseCase(securityService));
  getIt.registerFactory(
    () => ResetMasterPasswordUseCase(securityService),
  );
}
