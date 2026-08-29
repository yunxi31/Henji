# 痕迹 Henji — 离线加密日记 App（Flutter 工程母版）

中式纸质美学 · 离线优先 · 端到端零知识加密 · Google Drive 云端归档。
依据《离线加密日记 App PRD v1.1》与《高可扩展性架构设计规范》搭建的
Clean Architecture 工程骨架。

## 快速开始

```bash
flutter create . --project-name henji --platforms android,ios --org com.henji
flutter pub get
# Android 平台三处修改见 docs/ANDROID_SETUP.md（MainActivity / 权限 / minSdk）
flutter run
```

> `assets/papers/` 下为程序化生成的占位纹理，替换为真实纸张扫描图即可提升质感。
> 中文字体（Noto Serif SC / Noto Sans SC）按 pubspec 中注释段声明后启用。

## 架构总览（Clean Architecture）

```
lib/
├── main.dart              # 入口：DI 初始化 → 首启探测 → runApp
├── app.dart               # MaterialApp + 动态纸张主题 + 安全三态路由 + 生命周期锁屏
├── core/                  # 横切关注点（无业务语义）
│   ├── di/                # get_it 注入（datasource→repo→usecase 单向注册）
│   ├── security/          # 根密钥 Keystore 包裹、BIP-39 助记词、PBKDF2→AES-GCM、local_auth
│   ├── sync/              # CloudSyncProvider 多云抽象 + ZIP→AES-256-GCM 备份管道
│   ├── theme/             # PaperTheme 纸张策略（柔纸/木纸/棉麻/深色纸）+ 中式排版规范
│   ├── lifecycle/         # 闲置/后台超时计时器（1/3/5 分钟、立即锁定）
│   └── utils/             # 图片压缩转 Base64、中文日期、离线一言库
├── domain/                # 实体 / 仓库接口 / 用例（纯 Dart，零框架依赖）
├── data/                  # SQLCipher 数据库 + 迁移映射 + Drive 实现 + 仓库实现
└── presentation/          # 页面 / 组件 / Bloc / 编辑器动作注册表
```

依赖方向强制单向：`presentation → domain ← data`，core 被各层引用但不反向依赖。

## 六大核心安全与扩展机制

| 机制 | 关键文件 | 说明 |
|---|---|---|
| 根密钥与助记词 | `core/security/security_service.dart` | 根密钥=SHA-256(助记词熵)，主密码 PBKDF2 包裹后存 Keystore；助记词可 100% 重置 |
| SQLCipher 加密库 | `data/datasources/local/database_helper.dart` | `book_id`/`extra_data` 预留、事务保存、`kMigrations` Map 化迁移、递归 CTE 多级标签组合查询 |
| 多云同步契约 | `core/sync/cloud_sync_provider.dart` | 业务只依赖 `CloudSyncProvider` + `BackupNode`；注册表热插拔 |
| 备份零知识加密 | `core/sync/backup_archive_service.dart` | ZIP → 主密码派生 AES-256-GCM → `.enc`（自描述文件头 HENJIBK1） |
| 纸张策略 | `core/theme/paper_theme_manager.dart` | 四款内置纸 + 深浅色映射 + 运行时 register |
| 编辑器动作注册表 | `presentation/shared/editor_action_registry.dart` | 底栏按钮注册式扩展，注释区已留录音/AI 润色/位置示例 |

## 三条高频扩展路径（零业务改动）

**接入新云盘（WebDAV/OneDrive/iCloud）**
```dart
// core/di/injection.dart 中追加两行：
registry.register('webdav', (config) => WebDavSyncProvider(config));
```

**新增纸张**：构造一个 `PaperTheme` 实例，`manager.register(theme)`（或加入
`builtinPaperThemes`），底纹面板自动出现，正文/时钟框颜色联动。

**编辑器加按钮**（录音/AI 润色/插入位置）：在 `EditorActionRegistry.defaultRegistry()`
中 register 一条 `EditorAction`（注释区有现成模板），数据写入
`DiaryEntity.extraData`（`audio_path` / `geo_location` / `ai_polish_score`
的读写助手已内置），数据库零迁移。

## 安全设计要点

- 主密码从不落盘；根密钥仅在解锁期间存在于内存，`lock()` 即擦除。
- `.db` 文件由 SQLCipher AES-256 加密（验收 3.1 可提取文件验证乱码）。
- 云端备份为「客户端二次加密」密文，服务端零知识。
- 超时/切后台/手动三种锁屏触发源统一收敛到 `SecurityBloc`。

## 待完善（骨架之外的 PRD 范围）

Markdown/HTML/PDF 导出管道、备份定时器（退出应用自动备份）、
日期区间筛选的日期选择器 UI、纸张纹理真实扫描图、Noto 字体内置。
