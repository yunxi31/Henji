import 'package:henji/core/sync/cloud_sync_provider.dart';
import 'package:henji/core/theme/paper_theme_manager.dart';

/// 领域层对 core 模型进行语义别名（Alias Entity）：
///
/// - [BackupNodeEntity]：云端备份节点 —— 真实实现位于 core/sync，
///   保证「业务只依赖抽象契约」的同时满足领域目录的实体语义。
/// - [PaperThemeEntity]：纸张主题策略 —— 同理位于 core/theme。
typedef BackupNodeEntity = BackupNode;
typedef PaperThemeEntity = PaperTheme;
