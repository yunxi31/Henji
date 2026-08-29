# Android 平台配置指南（flutter create 之后必读）

本仓库已包含完整 `lib/`、`pubspec.yaml`、`assets/` 与 `analysis_options.yaml`。
因工程未随附平台壳，请先在仓库根目录执行：

```bash
flutter create . --project-name henji --platforms android,ios --org com.henji
flutter pub get
```

`flutter create` 会补齐缺失的 `android/`、`ios/` 平台目录，且**不会覆盖**已存在的
`lib/main.dart`、`pubspec.yaml` 等文件。随后按以下步骤做三处平台修改。

---

## 1. local_auth 生物识别：MainActivity 改为 FlutterFragmentActivity

`android/app/src/main/kotlin/com/henji/henji/MainActivity.kt`：

```kotlin
package com.henji.henji

import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity : FlutterFragmentActivity()
```

> `local_auth` 的 BiometricPrompt 依赖 AndroidX Fragment 语义，
> 继承 `FlutterActivity` 会直接抛 `no_fragment_activity` 异常。

## 2. AndroidManifest 权限

`android/app/src/main/AndroidManifest.xml` 的 `<manifest>` 下新增：

```xml
<!-- 生物识别（指纹/面容） -->
<uses-permission android:name="android.permission.USE_BIOMETRIC" />
<!-- Google Sign-In / Drive API 网络访问 -->
<uses-permission android:name="android.permission.INTERNET" />
```

## 3. minSdkVersion 提升

`android/app/build.gradle.kts`（或 `build.gradle`）中：

```kotlin
android {
    defaultConfig {
        minSdk = 23   // flutter_secure_storage / local_auth / sqflite_sqlcipher 要求
        targetSdk = 34
    }
}
```

## 4. Google Sign-In 联调前置条件

1. 在 Firebase / Google Cloud Console 创建 Android 应用，
   包名 `com.henji.henji`，录入调试与发布 SHA-1 指纹；
2. 下载 `google-services.json` 放入 `android/app/`（或仅配置 OAuth 客户端）；
3. Google Drive 备份使用 **appDataFolder** 隐藏目录权限
   （`https://www.googleapis.com/auth/drive.appdata`），无需用户可见的 Drive 文件授权。

> 未配置 SHA-1 时 `GoogleSignIn.signIn()` 会返回 `ApiException(10)`，
> 即 `GoogleDriveSyncProvider.authenticate()` 的失败分支。

## 5. 运行验证

```bash
flutter analyze      # 静态检查
flutter run          # 真机运行（模拟器不支持指纹）
```

验证 SQLCipher 生效：`adb shell run-as com.henji.henji` 拉取
`databases/henji_diary.db`，用常规 SQLite 工具打开应为乱码/要求密码（验收 3.1）。
