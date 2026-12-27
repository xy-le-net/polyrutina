
---

# go.dart: `check`

_запуск: 2026-12-24T17:12:39.244923_


## check

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 24.8s)
```

Результат: ok

> dart.bat run tools/audit/libmap.dart
```
$ $cmdline
modified: 24, new: 0, deleted: 0
report: D:\polyrutina\tools\audit/libmap.md
```

Результат: ok

> dart.bat run tools/audit/links.dart
```
$ $cmdline
broken links: 0, missing paths: 0
report: D:\polyrutina/tools/audit/links.md
```

Результат: ok



**exit code: 0**

---

# go.dart: `<none>`

_запуск: 2026-12-25T06:18:38.432487_

usage: dart run tools/go.dart <command> [args]
  check       analyze, both documentation audits
  prepare     clean, pub get, analyze — each as a stage
  build       build Windows and/or Android as separate stages (delegates to tools/build.dart)
              target: win | apk | all (default all)
  quarantine  run every test once; failed files are moved to test/_invalid/ (delegates to tools/audit/test.dart)
  full        run every tool in order, summary at the end; quarantine is destructive

**exit code: 1**

---

# go.dart: `full`

_запуск: 2026-12-25T06:19:01.293278_


## prepare: clean

> flutter.bat clean
```
$ $cmdline
Deleting build...                                                   9,3s
Deleting .dart_tool...                                              59ms
Deleting ephemeral...                                                3ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                               17ms
Deleting .flutter-plugins-dependencies...                            0ms
```

Результат: ok



## prepare: pub get

> flutter.bat pub get
```
$ $cmdline
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.8.0 available)
  audio_session 0.1.25 (0.2.4 available)
  build_runner 2.17.1 (2.17.2 available)
  camera_android_camerax 0.7.6+4 (0.7.6+5 available)
  camera_windows 0.2.6 (0.3.1 available)
  cli_util 0.4.2 (0.6.2 available)
  cross_file 0.3.5+5 (0.4.1 available)
  cupertino_icons 1.0.9 (2.0.0 available)
  dbus 0.7.15 (0.8.1 available)
  device_info_plus 11.5.0 (13.3.0 available)
  device_info_plus_platform_interface 7.0.3 (8.1.0 available)
  file_picker 10.3.10 (13.6.3 available)
  flutter_lints 4.0.0 (6.0.0 available)
  flutter_local_notifications 18.0.1 (23.2.0 available)
  flutter_local_notifications_linux 5.0.0 (9.0.0 available)
  flutter_local_notifications_platform_interface 8.0.0 (13.0.0 available)
  flutter_map 7.0.2 (8.4.0 available)
  flutter_native_splash 2.4.4 (2.4.8 available)
  flutter_riverpod 2.6.1 (3.5.0 available)
  flutter_timezone 3.0.1 (5.1.1 available)
  geolocator 13.0.4 (14.2.0 available)
  geolocator_android 4.6.2 (5.3.1 available)
  geolocator_windows 0.2.5 (0.3.1 available)
  image 4.3.0 (4.14.0 available)
  image_picker_android 0.8.13+25 (0.8.13+26 available)
  jni 1.2.1 (1.3.0 available)
  jni_flutter 1.1.0 (1.1.1 available)
  jni_util 1.0.0 (1.0.1 available)
  just_audio 0.9.46 (0.10.6 available)
  latlong2 0.9.1 (0.10.1 available)
  lints 4.0.0 (6.1.0 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  material_ui 1.13.0 (1.14.0 available)
  mgrs_dart 2.0.0 (3.0.0 available)
  native_toolchain_c 0.19.6 (0.19.7 available)
  open_filex 4.7.0 (5.0.0 available)
  package_info_plus 8.3.1 (10.2.2 available)
  package_info_plus_platform_interface 3.2.1 (4.1.0 available)
  path_provider 2.1.6 (2.1.7 available)
  path_provider_android 2.3.1 (2.3.2 available)
  path_provider_foundation 2.6.0 (2.6.1 available)
  path_provider_linux 2.2.2 (2.2.3 available)
  path_provider_windows 2.3.0 (2.3.1 available)
  permission_handler 11.4.0 (13.1.1 available)
  permission_handler_android 12.1.0 (14.2.1 available)
  proj4dart 2.1.0 (3.0.1 available)
  record 6.2.1 (7.2.0 available)
  record_android 1.5.2 (2.3.0 available)
  record_ios 1.2.1 (2.1.1 available)
  record_linux 1.3.1 (2.2.0 available)
  record_macos 1.2.2 (2.1.1 available)
  record_platform_interface 1.6.0 (2.2.0 available)
  record_web 1.3.0 (2.2.1 available)
  record_windows 1.0.7 (2.4.0 available)
  riverpod 2.6.1 (3.5.0 available)
  share_plus 10.1.4 (13.3.1 available)
  share_plus_platform_interface 5.0.2 (7.2.0 available)
  sqlite3 3.9.3 (3.9.4 available)
  sqlite3_flutter_libs 0.5.42 (0.6.0+eol available)
  test_api 0.7.14 (0.7.16 available)
  timezone 0.9.4 (0.11.2 available)
  unicode 0.3.1 (1.1.9 available)
  win32 5.15.0 (6.4.0 available)
  win32_registry 2.1.0 (3.0.3 available)
  xml 6.6.1 (7.2.0 available)
Got dependencies!
67 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

Результат: ok



## prepare: analyze

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 26.2s)
```

Результат: ok



## check

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 5.3s)
```

Результат: ok

> dart.bat run tools/audit/libmap.dart
```
$ $cmdline
modified: 36, new: 0, deleted: 0
report: D:\polyrutina\tools\audit/libmap.md
```

Результат: ok

> dart.bat run tools/audit/links.dart
```
$ $cmdline
broken links: 0, missing paths: 0
report: D:\polyrutina/tools/audit/links.md
```

Результат: ok



## quarantine

> dart.bat run tools/audit/test.dart
```
$ $cmdline
ledger sync: 2 added, 0 removed (tools/audit/test.md)
Auditing 17 file(s), 300s timeout each...
  [1/17] test\architecture\feature_boundaries_test.dart ... ok
  [2/17] test\core\application\providers_test.dart ... ok
  [3/17] test\core\data\atomic_json_test.dart ... ok
  [4/17] test\features\export_import\application\journal_archive_format_test.dart ... ok
  [5/17] test\features\export_import\presentation\incoming_archive_handler_test.dart ... ok
  [6/17] test\features\fields\data\json_field_repository_test.dart ... ok
  [7/17] test\features\routines\application\providers_test.dart ... ok
  [8/17] test\features\routines\data\json_routine_repository_test.dart ... ok
  [9/17] test\features\routines\domain\routine_transitions_test.dart ... ok
  [10/17] test\features\settings\data\theme_store_test.dart ... ok
  [11/17] test\features\settings\presentation\rubka_language_menu_test.dart ... ok
  [12/17] test\features\settings\presentation\rubka_scale_slider_test.dart ... ok
  [13/17] test\features\traces\data\json_trace_repository_test.dart ... ok
  [14/17] test\features\traces\trace_media_cleanup_test.dart ... ok
  [15/17] test\shared\presentation\duration_picker_test.dart ... ok
  [16/17] test\shared\presentation\link_text_test.dart ... ok
  [17/17] test\shared\presentation\media_viewer_test.dart ... ok

17 ok, 0 invalid.
```

Результат: ok



## build: windows

> dart.bat run tools/build.dart win
```
$ $cmdline
 вЂў version bumped: 0.1.3+21
> flutter.bat clean
Deleting build...                                                   12ms
Deleting .dart_tool...                                              25ms
Deleting ephemeral...                                                2ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                                2ms
Deleting .flutter-plugins-dependencies...                            0ms
> flutter.bat pub get
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.8.0 available)
  audio_session 0.1.25 (0.2.4 available)
  build_runner 2.17.1 (2.17.2 available)
  camera_android_camerax 0.7.6+4 (0.7.6+5 available)
  camera_windows 0.2.6 (0.3.1 available)
  cli_util 0.4.2 (0.6.2 available)
  cross_file 0.3.5+5 (0.4.1 available)
  cupertino_icons 1.0.9 (2.0.0 available)
  dbus 0.7.15 (0.8.1 available)
  device_info_plus 11.5.0 (13.3.0 available)
  device_info_plus_platform_interface 7.0.3 (8.1.0 available)
  file_picker 10.3.10 (13.6.3 available)
  flutter_lints 4.0.0 (6.0.0 available)
  flutter_local_notifications 18.0.1 (23.2.0 available)
  flutter_local_notifications_linux 5.0.0 (9.0.0 available)
  flutter_local_notifications_platform_interface 8.0.0 (13.0.0 available)
  flutter_map 7.0.2 (8.4.0 available)
  flutter_native_splash 2.4.4 (2.4.8 available)
  flutter_riverpod 2.6.1 (3.5.0 available)
  flutter_timezone 3.0.1 (5.1.1 available)
  geolocator 13.0.4 (14.2.0 available)
  geolocator_android 4.6.2 (5.3.1 available)
  geolocator_windows 0.2.5 (0.3.1 available)
  image 4.3.0 (4.14.0 available)
  image_picker_android 0.8.13+25 (0.8.13+26 available)
  jni 1.2.1 (1.3.0 available)
  jni_flutter 1.1.0 (1.1.1 available)
  jni_util 1.0.0 (1.0.1 available)
  just_audio 0.9.46 (0.10.6 available)
  latlong2 0.9.1 (0.10.1 available)
  lints 4.0.0 (6.1.0 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  material_ui 1.13.0 (1.14.0 available)
  mgrs_dart 2.0.0 (3.0.0 available)
  native_toolchain_c 0.19.6 (0.19.7 available)
  open_filex 4.7.0 (5.0.0 available)
  package_info_plus 8.3.1 (10.2.2 available)
  package_info_plus_platform_interface 3.2.1 (4.1.0 available)
  path_provider 2.1.6 (2.1.7 available)
  path_provider_android 2.3.1 (2.3.2 available)
  path_provider_foundation 2.6.0 (2.6.1 available)
  path_provider_linux 2.2.2 (2.2.3 available)
  path_provider_windows 2.3.0 (2.3.1 available)
  permission_handler 11.4.0 (13.1.1 available)
  permission_handler_android 12.1.0 (14.2.1 available)
  proj4dart 2.1.0 (3.0.1 available)
  record 6.2.1 (7.2.0 available)
  record_android 1.5.2 (2.3.0 available)
  record_ios 1.2.1 (2.1.1 available)
  record_linux 1.3.1 (2.2.0 available)
  record_macos 1.2.2 (2.1.1 available)
  record_platform_interface 1.6.0 (2.2.0 available)
  record_web 1.3.0 (2.2.1 available)
  record_windows 1.0.7 (2.4.0 available)
  riverpod 2.6.1 (3.5.0 available)
  share_plus 10.1.4 (13.3.1 available)
  share_plus_platform_interface 5.0.2 (7.2.0 available)
  sqlite3 3.9.3 (3.9.4 available)
  sqlite3_flutter_libs 0.5.42 (0.6.0+eol available)
  test_api 0.7.14 (0.7.16 available)
  timezone 0.9.4 (0.11.2 available)
  unicode 0.3.1 (1.1.9 available)
  win32 5.15.0 (6.4.0 available)
  win32_registry 2.1.0 (3.0.3 available)
  xml 6.6.1 (7.2.0 available)
Got dependencies!
67 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
> flutter.bat analyze
Analyzing polyrutina...                                         
No issues found! (ran in 7.6s)
> flutter.bat build windows --release
Building Windows application...                                   392,0s
РІв‚¬С™ Built build\windows\x64\runner\Release\polyrutina.exe
```

Результат: ok



## build: android

> dart.bat run tools/build.dart apk --no-prep --no-bump
```
$ $cmdline
> flutter.bat build apk --release
Running Gradle task 'assembleRelease'...                        
Font asset "CupertinoIcons.ttf" was tree-shaken, reducing it from 257628 to 844 bytes (99.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 11380 bytes (99.3% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                          760,9s
РІв‚¬С™ Built build\app\outputs\flutter-apk\app-release.apk (70.5MB)
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, package_info_plus, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
 вЂў apk renamed: build/app/outputs/flutter-apk/polyx-0.1.3.21.apk
```

Результат: ok



## full summary

- **prepare: clean**: ok
- **prepare: pub get**: ok
- **prepare: analyze**: ok
- **check**: ok
- **quarantine**: ok
- **build: windows**: ok
- **build: android**: ok

**exit code: 0**

---

# go.dart: `check`

_запуск: 2026-12-25T18:34:28.697672_


## check

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 26.4s)
```

Результат: ok

> dart.bat run tools/audit/libmap.dart
```
$ $cmdline
modified: 36, new: 0, deleted: 0
report: D:\polyrutina\tools\audit/libmap.md
```

Результат: ok

> dart.bat run tools/audit/links.dart
```
$ $cmdline
broken links: 0, missing paths: 22
report: D:\polyrutina/tools/audit/links.md
```

Результат: ok



**exit code: 0**

---

# go.dart: `check`

_запуск: 2026-12-25T21:40:10.205113_


## check

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 13.1s)
```

Результат: ok

> dart.bat run tools/audit/libmap.dart
```
$ $cmdline
modified: 38, new: 0, deleted: 0
report: D:\polyrutina\tools\audit/libmap.md
```

Результат: ok

> dart.bat run tools/audit/links.dart
```
$ $cmdline
broken links: 0, missing paths: 22
report: D:\polyrutina/tools/audit/links.md
```

Результат: ok



**exit code: 0**

---

# go.dart: `check`

_запуск: 2026-12-25T21:42:08.736957_


## check

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 6.6s)
```

Результат: ok

> dart.bat run tools/audit/libmap.dart
```
$ $cmdline
modified: 38, new: 0, deleted: 0
report: D:\polyrutina\tools\audit/libmap.md
```

Результат: ok

> dart.bat run tools/audit/links.dart
```
$ $cmdline
broken links: 0, missing paths: 0
report: D:\polyrutina/tools/audit/links.md
```

Результат: ok



**exit code: 0**

---

# go.dart: `full`

_запуск: 2026-12-26T05:32:53.177109_


## prepare: clean

> flutter.bat clean
```
$ $cmdline
Deleting build...                                                  13,2s
Deleting .dart_tool...                                             106ms
Deleting ephemeral...                                                2ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                               24ms
Deleting .flutter-plugins-dependencies...                            0ms
```

Результат: ok



## prepare: pub get

> flutter.bat pub get
```
$ $cmdline

---

# go.dart: `full`

_запуск: 2026-12-26T12:27:33.230409_


## prepare: clean

> flutter.bat clean
```
$ $cmdline
Deleting build...                                                   19ms
Deleting .dart_tool...                                              13ms
```

Результат: ok



## prepare: pub get

> flutter.bat pub get
```
$ $cmdline
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.8.0 available)
  audio_session 0.1.25 (0.2.4 available)
  build_runner 2.17.1 (2.17.2 available)
  camera_android_camerax 0.7.6+4 (0.7.6+5 available)
  camera_windows 0.2.6 (0.3.1 available)
  cli_util 0.4.2 (0.6.2 available)
  cross_file 0.3.5+5 (0.4.1 available)
  cupertino_icons 1.0.9 (2.0.0 available)
  dbus 0.7.15 (0.8.1 available)
  device_info_plus 11.5.0 (13.3.0 available)
  device_info_plus_platform_interface 7.0.3 (8.1.0 available)
  file_picker 10.3.10 (13.6.3 available)
  flutter_lints 4.0.0 (6.0.0 available)
  flutter_local_notifications 18.0.1 (23.2.0 available)
  flutter_local_notifications_linux 5.0.0 (9.0.0 available)
  flutter_local_notifications_platform_interface 8.0.0 (13.0.0 available)
  flutter_map 7.0.2 (8.4.0 available)
  flutter_native_splash 2.4.4 (2.4.8 available)
  flutter_riverpod 2.6.1 (3.5.0 available)
  flutter_timezone 3.0.1 (5.1.1 available)
  geolocator 13.0.4 (14.2.0 available)
  geolocator_android 4.6.2 (5.3.1 available)
  geolocator_windows 0.2.5 (0.3.1 available)
  image 4.3.0 (4.14.0 available)
  image_picker_android 0.8.13+25 (0.8.13+26 available)
  jni 1.2.1 (1.3.0 available)
  jni_flutter 1.1.0 (1.1.1 available)
  jni_util 1.0.0 (1.0.1 available)
  just_audio 0.9.46 (0.10.6 available)
  latlong2 0.9.1 (0.10.1 available)
  lints 4.0.0 (6.1.0 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  material_ui 1.13.0 (1.14.0 available)
  mgrs_dart 2.0.0 (3.0.0 available)
  native_toolchain_c 0.19.6 (0.19.7 available)
  open_filex 4.7.0 (5.0.0 available)
  package_info_plus 8.3.1 (10.2.2 available)
  package_info_plus_platform_interface 3.2.1 (4.1.0 available)
  path_provider 2.1.6 (2.1.7 available)
  path_provider_android 2.3.1 (2.3.2 available)
  path_provider_foundation 2.6.0 (2.6.1 available)
  path_provider_linux 2.2.2 (2.2.3 available)
  path_provider_windows 2.3.0 (2.3.1 available)
  permission_handler 11.4.0 (13.1.1 available)
  permission_handler_android 12.1.0 (14.2.1 available)
  petitparser 7.3.0 (7.4.0 available)
  proj4dart 2.1.0 (3.0.1 available)
  record 6.2.1 (7.2.0 available)
  record_android 1.5.2 (2.3.0 available)
  record_ios 1.2.1 (2.1.1 available)
  record_linux 1.3.1 (2.2.0 available)
  record_macos 1.2.2 (2.1.1 available)
  record_platform_interface 1.6.0 (2.2.0 available)
  record_web 1.3.0 (2.2.1 available)
  record_windows 1.0.7 (2.4.0 available)
  riverpod 2.6.1 (3.5.0 available)
  share_plus 10.1.4 (13.3.1 available)
  share_plus_platform_interface 5.0.2 (7.2.0 available)
  sqlite3 3.9.3 (3.9.4 available)
  sqlite3_flutter_libs 0.5.42 (0.6.0+eol available)
  test_api 0.7.14 (0.7.16 available)
  timezone 0.9.4 (0.11.2 available)
  unicode 0.3.1 (1.1.9 available)
  win32 5.15.0 (6.4.0 available)
  win32_registry 2.1.0 (3.0.3 available)
  xml 6.6.1 (7.4.0 available)
Got dependencies!
68 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

Результат: ok



## prepare: analyze

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 91.6s)
```

Результат: ok



## check

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 10.5s)
```

Результат: ok

> dart.bat run tools/audit/libmap.dart
```
$ $cmdline
modified: 42, new: 0, deleted: 0
report: D:\polyrutina\tools\audit/libmap.md
```

Результат: ok

> dart.bat run tools/audit/links.dart
```
$ $cmdline
broken links: 0, missing paths: 0
report: D:\polyrutina/tools/audit/links.md
```

Результат: ok



## quarantine

> dart.bat run tools/audit/test.dart
```
$ $cmdline
ledger sync: 0 added, 20 removed (tools/audit/test.md)
Auditing 17 file(s), 300s timeout each...
  [1/17] test\architecture\feature_boundaries_test.dart ... ok
  [2/17] test\core\application\providers_test.dart ... ok
  [3/17] test\core\data\atomic_json_test.dart ... ok
  [4/17] test\features\export_import\application\journal_archive_format_test.dart ... ok
  [5/17] test\features\export_import\presentation\incoming_archive_handler_test.dart ... ok
  [6/17] test\features\fields\data\json_field_repository_test.dart ... ok
  [7/17] test\features\routines\application\providers_test.dart ... ok
  [8/17] test\features\routines\data\json_routine_repository_test.dart ... ok
  [9/17] test\features\routines\domain\routine_transitions_test.dart ... ok
  [10/17] test\features\settings\data\theme_store_test.dart ... ok
  [11/17] test\features\settings\presentation\rubka_language_menu_test.dart ... ok
  [12/17] test\features\settings\presentation\rubka_scale_slider_test.dart ... ok
  [13/17] test\features\traces\data\json_trace_repository_test.dart ... ok
  [14/17] test\features\traces\trace_media_cleanup_test.dart ... ok
  [15/17] test\shared\presentation\duration_picker_test.dart ... ok
  [16/17] test\shared\presentation\link_text_test.dart ... ok
  [17/17] test\shared\presentation\media_viewer_test.dart ... ok

17 ok, 0 invalid.
```

Результат: ok



## build: windows

> dart.bat run tools/build.dart win
```
$ $cmdline
 вЂў version bumped: 0.1.3+22
> flutter.bat clean
Deleting build...                                                    9ms
Deleting .dart_tool...                                              15ms
Deleting ephemeral...                                               20ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                                3ms
Deleting .flutter-plugins-dependencies...                            0ms
> flutter.bat pub get
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.8.0 available)
  audio_session 0.1.25 (0.2.4 available)
  build_runner 2.17.1 (2.17.2 available)
  camera_android_camerax 0.7.6+4 (0.7.6+5 available)
  camera_windows 0.2.6 (0.3.1 available)
  cli_util 0.4.2 (0.6.2 available)
  cross_file 0.3.5+5 (0.4.1 available)
  cupertino_icons 1.0.9 (2.0.0 available)
  dbus 0.7.15 (0.8.1 available)
  device_info_plus 11.5.0 (13.3.0 available)
  device_info_plus_platform_interface 7.0.3 (8.1.0 available)
  file_picker 10.3.10 (13.6.3 available)
  flutter_lints 4.0.0 (6.0.0 available)
  flutter_local_notifications 18.0.1 (23.2.0 available)
  flutter_local_notifications_linux 5.0.0 (9.0.0 available)
  flutter_local_notifications_platform_interface 8.0.0 (13.0.0 available)
  flutter_map 7.0.2 (8.4.0 available)
  flutter_native_splash 2.4.4 (2.4.8 available)
  flutter_riverpod 2.6.1 (3.5.0 available)
  flutter_timezone 3.0.1 (5.1.1 available)
  geolocator 13.0.4 (14.2.0 available)
  geolocator_android 4.6.2 (5.3.1 available)
  geolocator_windows 0.2.5 (0.3.1 available)
  image 4.3.0 (4.14.0 available)
  image_picker_android 0.8.13+25 (0.8.13+26 available)
  jni 1.2.1 (1.3.0 available)
  jni_flutter 1.1.0 (1.1.1 available)
  jni_util 1.0.0 (1.0.1 available)
  just_audio 0.9.46 (0.10.6 available)
  latlong2 0.9.1 (0.10.1 available)
  lints 4.0.0 (6.1.0 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  material_ui 1.13.0 (1.14.0 available)
  mgrs_dart 2.0.0 (3.0.0 available)
  native_toolchain_c 0.19.6 (0.19.7 available)
  open_filex 4.7.0 (5.0.0 available)
  package_info_plus 8.3.1 (10.2.2 available)
  package_info_plus_platform_interface 3.2.1 (4.1.0 available)
  path_provider 2.1.6 (2.1.7 available)
  path_provider_android 2.3.1 (2.3.2 available)
  path_provider_foundation 2.6.0 (2.6.1 available)
  path_provider_linux 2.2.2 (2.2.3 available)
  path_provider_windows 2.3.0 (2.3.1 available)
  permission_handler 11.4.0 (13.1.1 available)
  permission_handler_android 12.1.0 (14.2.1 available)
  petitparser 7.3.0 (7.4.0 available)
  proj4dart 2.1.0 (3.0.1 available)
  record 6.2.1 (7.2.0 available)
  record_android 1.5.2 (2.3.0 available)
  record_ios 1.2.1 (2.1.1 available)
  record_linux 1.3.1 (2.2.0 available)
  record_macos 1.2.2 (2.1.1 available)
  record_platform_interface 1.6.0 (2.2.0 available)
  record_web 1.3.0 (2.2.1 available)
  record_windows 1.0.7 (2.4.0 available)
  riverpod 2.6.1 (3.5.0 available)
  share_plus 10.1.4 (13.3.1 available)
  share_plus_platform_interface 5.0.2 (7.2.0 available)
  sqlite3 3.9.3 (3.9.4 available)
  sqlite3_flutter_libs 0.5.42 (0.6.0+eol available)
  test_api 0.7.14 (0.7.16 available)
  timezone 0.9.4 (0.11.2 available)
  unicode 0.3.1 (1.1.9 available)
  win32 5.15.0 (6.4.0 available)
  win32_registry 2.1.0 (3.0.3 available)
  xml 6.6.1 (7.4.0 available)
Got dependencies!
68 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
> flutter.bat analyze
Analyzing polyrutina...                                         
No issues found! (ran in 13.2s)
> flutter.bat build windows --release
Building Windows application...                                   447,7s
РІв‚¬С™ Built build\windows\x64\runner\Release\polyrutina.exe
```

Результат: ok



## build: android

> dart.bat run tools/build.dart apk --no-prep --no-bump
```
$ $cmdline
> flutter.bat build apk --release
Running Gradle task 'assembleRelease'...                        
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 11380 bytes (99.3% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Font asset "CupertinoIcons.ttf" was tree-shaken, reducing it from 257628 to 844 bytes (99.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                          989,5s
РІв‚¬С™ Built build\app\outputs\flutter-apk\app-release.apk (70.5MB)
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, package_info_plus, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
 вЂў apk renamed: build/app/outputs/flutter-apk/polyx-0.1.3.22.apk
```

Результат: ok



## full summary

- **prepare: clean**: ok
- **prepare: pub get**: ok
- **prepare: analyze**: ok
- **check**: ok
- **quarantine**: ok
- **build: windows**: ok
- **build: android**: ok

**exit code: 0**

---

# go.dart: `full`

_запуск: 2026-12-26T17:51:31.363286_


## prepare: clean

> flutter.bat clean
```
$ $cmdline
Deleting build...                                                   8,9s
Deleting .dart_tool...                                              72ms
Deleting ephemeral...                                                2ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                               10ms
Deleting ephemeral...                                               15ms
Deleting .flutter-plugins-dependencies...                            0ms
```

Результат: ok



## prepare: pub get

> flutter.bat pub get
```
$ $cmdline
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.8.0 available)
  audio_session 0.1.25 (0.2.4 available)
  build_runner 2.17.1 (2.17.2 available)
  camera_android_camerax 0.7.6+4 (0.7.6+5 available)
  camera_windows 0.2.6 (0.3.1 available)
  cli_util 0.4.2 (0.6.2 available)
  cross_file 0.3.5+5 (0.4.1 available)
  cupertino_icons 1.0.9 (2.0.0 available)
  dbus 0.7.15 (0.8.1 available)
  device_info_plus 11.5.0 (13.3.0 available)
  device_info_plus_platform_interface 7.0.3 (8.1.0 available)
  file_picker 10.3.10 (13.6.3 available)
  flutter_lints 4.0.0 (6.0.0 available)
  flutter_local_notifications 18.0.1 (23.2.0 available)
  flutter_local_notifications_linux 5.0.0 (9.0.0 available)
  flutter_local_notifications_platform_interface 8.0.0 (13.0.0 available)
  flutter_map 7.0.2 (8.4.0 available)
  flutter_native_splash 2.4.4 (2.4.8 available)
  flutter_riverpod 2.6.1 (3.5.0 available)
  flutter_timezone 3.0.1 (5.1.1 available)
  geolocator 13.0.4 (14.2.0 available)
  geolocator_android 4.6.2 (5.3.1 available)
  geolocator_windows 0.2.5 (0.3.1 available)
  image 4.3.0 (4.14.0 available)
  image_picker_android 0.8.13+25 (0.8.13+26 available)
  jni 1.2.1 (1.3.0 available)
  jni_flutter 1.1.0 (1.1.1 available)
  jni_util 1.0.0 (1.0.1 available)
  just_audio 0.9.46 (0.10.6 available)
  latlong2 0.9.1 (0.10.1 available)
  lints 4.0.0 (6.1.0 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  material_ui 1.13.0 (1.14.0 available)
  mgrs_dart 2.0.0 (3.0.0 available)
  native_toolchain_c 0.19.6 (0.19.7 available)
  open_filex 4.7.0 (5.0.0 available)
  package_info_plus 8.3.1 (10.2.2 available)
  package_info_plus_platform_interface 3.2.1 (4.1.0 available)
  path_provider 2.1.6 (2.1.7 available)
  path_provider_android 2.3.1 (2.3.2 available)
  path_provider_foundation 2.6.0 (2.6.1 available)
  path_provider_linux 2.2.2 (2.2.3 available)
  path_provider_windows 2.3.0 (2.3.1 available)
  permission_handler 11.4.0 (13.1.1 available)
  permission_handler_android 12.1.0 (14.2.1 available)
  petitparser 7.3.0 (7.4.0 available)
  proj4dart 2.1.0 (3.0.1 available)
  record 6.2.1 (7.2.0 available)
  record_android 1.5.2 (2.3.0 available)
  record_ios 1.2.1 (2.1.1 available)
  record_linux 1.3.1 (2.2.0 available)
  record_macos 1.2.2 (2.1.1 available)
  record_platform_interface 1.6.0 (2.2.0 available)
  record_web 1.3.0 (2.2.1 available)
  record_windows 1.0.7 (2.4.0 available)
  riverpod 2.6.1 (3.5.0 available)
  share_plus 10.1.4 (13.3.1 available)
  share_plus_platform_interface 5.0.2 (7.2.0 available)
  sqlite3 3.9.3 (3.9.4 available)
  sqlite3_flutter_libs 0.5.42 (0.6.0+eol available)
  test_api 0.7.14 (0.7.16 available)
  timezone 0.9.4 (0.11.2 available)
  unicode 0.3.1 (1.1.9 available)
  win32 5.15.0 (6.4.0 available)
  win32_registry 2.1.0 (3.0.3 available)
  xml 6.6.1 (7.4.0 available)
Got dependencies!
68 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

Результат: ok



## prepare: analyze

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 18.7s)
```

Результат: ok



## check

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 6.3s)
```

Результат: ok

> dart.bat run tools/audit/libmap.dart
```
$ $cmdline
modified: 45, new: 1, deleted: 0
report: D:\polyrutina\tools\audit/libmap.md
```

Результат: ok

> dart.bat run tools/audit/links.dart
```
$ $cmdline
broken links: 0, missing paths: 0
report: D:\polyrutina/tools/audit/links.md
```

Результат: ok



## quarantine

> dart.bat run tools/audit/test.dart
```
$ $cmdline
Auditing 17 file(s), 300s timeout each...
  [1/17] test\architecture\feature_boundaries_test.dart ... ok
  [2/17] test\core\application\providers_test.dart ... ok
  [3/17] test\core\data\atomic_json_test.dart ... ok
  [4/17] test\features\export_import\application\journal_archive_format_test.dart ... failed
  [5/17] test\features\export_import\presentation\incoming_archive_handler_test.dart ... ok
  [6/17] test\features\fields\data\json_field_repository_test.dart ... ok
  [7/17] test\features\routines\application\providers_test.dart ... ok
  [8/17] test\features\routines\data\json_routine_repository_test.dart ... ok
  [9/17] test\features\routines\domain\routine_transitions_test.dart ... ok
  [10/17] test\features\settings\data\theme_store_test.dart ... ok
  [11/17] test\features\settings\presentation\rubka_language_menu_test.dart ... ok
  [12/17] test\features\settings\presentation\rubka_scale_slider_test.dart ... ok
  [13/17] test\features\traces\data\json_trace_repository_test.dart ... ok
  [14/17] test\features\traces\trace_media_cleanup_test.dart ... ok
  [15/17] test\shared\presentation\duration_picker_test.dart ... ok
  [16/17] test\shared\presentation\link_text_test.dart ... ok
  [17/17] test\shared\presentation\media_viewer_test.dart ... ok

16 ok, 1 invalid.
  invalid: test\features\export_import\application\journal_archive_format_test.dart (failed: 00:00 +0: loading D:/polyrutina/test/features/export_import/application/journal_archive_format_test.dart                вЂ¦)

Moving 1 file(s) to test/_invalid/...
  moved: test\features\export_import\application\journal_archive_format_test.dart -> test/_invalid\features\export_import\application\journal_archive_format_test_._dart
  output: test/_invalid\features\export_import\application\journal_archive_format_test_._dart.txt
```

Результат: ok



## build: windows

> dart.bat run tools/build.dart win
```
$ $cmdline
 вЂў version bumped: 0.1.3+23
> flutter.bat clean
Deleting build...                                                   59ms
Deleting .dart_tool...                                              15ms
Deleting ephemeral...                                                9ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                                4ms
Deleting .flutter-plugins-dependencies...                            0ms
> flutter.bat pub get
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.8.0 available)
  audio_session 0.1.25 (0.2.4 available)
  build_runner 2.17.1 (2.17.2 available)
  camera_android_camerax 0.7.6+4 (0.7.6+5 available)
  camera_windows 0.2.6 (0.3.1 available)
  cli_util 0.4.2 (0.6.2 available)
  cross_file 0.3.5+5 (0.4.1 available)
  cupertino_icons 1.0.9 (2.0.0 available)
  dbus 0.7.15 (0.8.1 available)
  device_info_plus 11.5.0 (13.3.0 available)
  device_info_plus_platform_interface 7.0.3 (8.1.0 available)
  file_picker 10.3.10 (13.6.3 available)
  flutter_lints 4.0.0 (6.0.0 available)
  flutter_local_notifications 18.0.1 (23.2.0 available)
  flutter_local_notifications_linux 5.0.0 (9.0.0 available)
  flutter_local_notifications_platform_interface 8.0.0 (13.0.0 available)
  flutter_map 7.0.2 (8.4.0 available)
  flutter_native_splash 2.4.4 (2.4.8 available)
  flutter_riverpod 2.6.1 (3.5.0 available)
  flutter_timezone 3.0.1 (5.1.1 available)
  geolocator 13.0.4 (14.2.0 available)
  geolocator_android 4.6.2 (5.3.1 available)
  geolocator_windows 0.2.5 (0.3.1 available)
  image 4.3.0 (4.14.0 available)
  image_picker_android 0.8.13+25 (0.8.13+26 available)
  jni 1.2.1 (1.3.0 available)
  jni_flutter 1.1.0 (1.1.1 available)
  jni_util 1.0.0 (1.0.1 available)
  just_audio 0.9.46 (0.10.6 available)
  latlong2 0.9.1 (0.10.1 available)
  lints 4.0.0 (6.1.0 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  material_ui 1.13.0 (1.14.0 available)
  mgrs_dart 2.0.0 (3.0.0 available)
  native_toolchain_c 0.19.6 (0.19.7 available)
  open_filex 4.7.0 (5.0.0 available)
  package_info_plus 8.3.1 (10.2.2 available)
  package_info_plus_platform_interface 3.2.1 (4.1.0 available)
  path_provider 2.1.6 (2.1.7 available)
  path_provider_android 2.3.1 (2.3.2 available)
  path_provider_foundation 2.6.0 (2.6.1 available)
  path_provider_linux 2.2.2 (2.2.3 available)
  path_provider_windows 2.3.0 (2.3.1 available)
  permission_handler 11.4.0 (13.1.1 available)
  permission_handler_android 12.1.0 (14.2.1 available)
  petitparser 7.3.0 (7.4.0 available)
  proj4dart 2.1.0 (3.0.1 available)
  record 6.2.1 (7.2.0 available)
  record_android 1.5.2 (2.3.0 available)
  record_ios 1.2.1 (2.1.1 available)
  record_linux 1.3.1 (2.2.0 available)
  record_macos 1.2.2 (2.1.1 available)
  record_platform_interface 1.6.0 (2.2.0 available)
  record_web 1.3.0 (2.2.1 available)
  record_windows 1.0.7 (2.4.0 available)
  riverpod 2.6.1 (3.5.0 available)
  share_plus 10.1.4 (13.3.1 available)
  share_plus_platform_interface 5.0.2 (7.2.0 available)
  sqlite3 3.9.3 (3.9.4 available)
  sqlite3_flutter_libs 0.5.42 (0.6.0+eol available)
  test_api 0.7.14 (0.7.16 available)
  timezone 0.9.4 (0.11.2 available)
  unicode 0.3.1 (1.1.9 available)
  win32 5.15.0 (6.4.0 available)
  win32_registry 2.1.0 (3.0.3 available)
  xml 6.6.1 (7.4.0 available)
Got dependencies!
68 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
> flutter.bat analyze
Analyzing polyrutina...                                         
No issues found! (ran in 6.1s)
> flutter.bat build windows --release
Building Windows application...                                   378,1s
РІв‚¬С™ Built build\windows\x64\runner\Release\polyrutina.exe
```

Результат: ok



## build: android

> dart.bat run tools/build.dart apk --no-prep --no-bump
```
$ $cmdline
> flutter.bat build apk --release
Running Gradle task 'assembleRelease'...                        
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 11380 bytes (99.3% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Font asset "CupertinoIcons.ttf" was tree-shaken, reducing it from 257628 to 844 bytes (99.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                          705,5s
РІв‚¬С™ Built build\app\outputs\flutter-apk\app-release.apk (70.6MB)
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, package_info_plus, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
 вЂў apk renamed: build/app/outputs/flutter-apk/polyx-0.1.3.23.apk
```

Результат: ok



## full summary

- **prepare: clean**: ok
- **prepare: pub get**: ok
- **prepare: analyze**: ok
- **check**: ok
- **quarantine**: ok
- **build: windows**: ok
- **build: android**: ok

**exit code: 0**

---

# go.dart: `check`

_запуск: 2026-12-26T19:28:39.495441_


## check

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 92.3s)
```

Результат: ok

> dart.bat run tools/audit/libmap.dart
```
$ $cmdline
modified: 45, new: 1, deleted: 0
report: D:\polyrutina\tools\audit/libmap.md
```

Результат: ok

> dart.bat run tools/audit/links.dart
```
$ $cmdline
broken links: 0, missing paths: 0
report: D:\polyrutina/tools/audit/links.md
```

Результат: ok



**exit code: 0**

---

# go.dart: `build win`

_запуск: 2026-12-26T19:35:35.411973_


## build: windows

> dart.bat run tools/build.dart win
```
$ $cmdline
 вЂў version bumped: 0.1.3+24
> flutter.bat clean
Deleting build...                                               
Deleting build...                                                  14,3s
Deleting .dart_tool...                                             136ms
Deleting ephemeral...                                                2ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                               64ms
Deleting .flutter-plugins-dependencies...                            0ms
Failed to remove D:\polyrutina\build. A background process (e.g. Gradle daemon or Java) is locking files in the directory.
To automatically stop Gradle daemons during clean, run:
  flutter clean --stop-gradle
Or manually stop daemons:
  cd android && ./gradlew --stop
> flutter.bat pub get
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.8.1 available)
  audio_session 0.1.25 (0.2.4 available)
  build_runner 2.17.1 (2.17.2 available)
  camera_android_camerax 0.7.6+4 (0.7.6+5 available)
  camera_windows 0.2.6 (0.3.1 available)
  cli_util 0.4.2 (0.6.2 available)
  cross_file 0.3.5+5 (0.4.1 available)
  cupertino_icons 1.0.9 (2.0.0 available)
  dbus 0.7.15 (0.8.1 available)
  device_info_plus 11.5.0 (13.3.0 available)
  device_info_plus_platform_interface 7.0.3 (8.1.0 available)
  file_picker 10.3.10 (13.6.3 available)
  flutter_lints 4.0.0 (6.0.0 available)
  flutter_local_notifications 18.0.1 (23.2.0 available)
  flutter_local_notifications_linux 5.0.0 (9.0.0 available)
  flutter_local_notifications_platform_interface 8.0.0 (13.0.0 available)
  flutter_map 7.0.2 (8.4.0 available)
  flutter_native_splash 2.4.4 (2.4.8 available)
  flutter_riverpod 2.6.1 (3.5.0 available)
  flutter_timezone 3.0.1 (5.1.1 available)
  geolocator 13.0.4 (14.2.0 available)
  geolocator_android 4.6.2 (5.3.1 available)
  geolocator_windows 0.2.5 (0.3.1 available)
  image 4.3.0 (4.14.0 available)
  image_picker_android 0.8.13+25 (0.8.13+26 available)
  jni 1.2.1 (1.3.0 available)
  jni_flutter 1.1.0 (1.1.1 available)
  jni_util 1.0.0 (1.0.1 available)
  just_audio 0.9.46 (0.10.6 available)
  latlong2 0.9.1 (0.10.1 available)
  lints 4.0.0 (6.1.0 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  material_ui 1.13.0 (1.14.0 available)
  mgrs_dart 2.0.0 (3.0.0 available)
  native_toolchain_c 0.19.6 (0.19.7 available)
  open_filex 4.7.0 (5.0.0 available)
  package_info_plus 8.3.1 (10.2.2 available)
  package_info_plus_platform_interface 3.2.1 (4.1.0 available)
  path_provider 2.1.6 (2.1.7 available)
  path_provider_android 2.3.1 (2.3.2 available)
  path_provider_foundation 2.6.0 (2.6.1 available)
  path_provider_linux 2.2.2 (2.2.3 available)
  path_provider_windows 2.3.0 (2.3.1 available)
  permission_handler 11.4.0 (13.1.1 available)
  permission_handler_android 12.1.0 (14.2.1 available)
  petitparser 7.3.0 (7.4.0 available)
  proj4dart 2.1.0 (3.0.1 available)
  record 6.2.1 (7.2.0 available)
  record_android 1.5.2 (2.3.0 available)
  record_ios 1.2.1 (2.1.1 available)
  record_linux 1.3.1 (2.2.0 available)
  record_macos 1.2.2 (2.1.1 available)
  record_platform_interface 1.6.0 (2.2.0 available)
  record_web 1.3.0 (2.2.1 available)
  record_windows 1.0.7 (2.4.0 available)
  riverpod 2.6.1 (3.5.0 available)
  share_plus 10.1.4 (13.3.1 available)
  share_plus_platform_interface 5.0.2 (7.2.0 available)
  sqlite3 3.9.3 (3.9.4 available)
  sqlite3_flutter_libs 0.5.42 (0.6.0+eol available)
  test_api 0.7.14 (0.7.16 available)
  timezone 0.9.4 (0.11.2 available)
  unicode 0.3.1 (1.1.9 available)
  win32 5.15.0 (6.4.0 available)
  win32_registry 2.1.0 (3.0.3 available)
  xml 6.6.1 (7.4.0 available)
Got dependencies!
68 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
> flutter.bat analyze
Analyzing polyrutina...                                         
No issues found! (ran in 8.0s)
> flutter.bat build windows --release
Building Windows application...                                 
Building Windows application...                                   446,0s
LINK : fatal error LNK1104: РїС—Р…РїС—Р… РіВ¤В РїС—Р…РїС—Р…РїС—Р…РїС—Р… РїС—Р…РїС—Р…РїС—Р…РїС—Р…РїС—Р…РїС—Р… РґВ В©РїС—Р… "D:\polyrutina\build\windows\x64\runner\Release\polyrutina.exe" [D:\polyrutina\build\windows\x64\runner\polyrutina.vcxproj]
Build process failed.
```

Результат: FAIL (exit 1)



**exit code: 1**

---

# go.dart: `full`

_запуск: 2026-12-26T21:57:25.246530_


## prepare: clean

> flutter.bat clean
```
$ $cmdline
Deleting build...                                               
Deleting build...                                                2В 173ms
Deleting .dart_tool...                                              47ms
Deleting ephemeral...                                                3ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                                4ms
Deleting ephemeral...                                               14ms
Deleting .flutter-plugins-dependencies...                            0ms
Failed to remove D:\polyrutina\build. A background process (e.g. Gradle daemon or Java) is locking files in the directory.
To automatically stop Gradle daemons during clean, run:
  flutter clean --stop-gradle
Or manually stop daemons:
  cd android && ./gradlew --stop
```

Результат: ok



## prepare: pub get

> flutter.bat pub get
```
$ $cmdline
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.8.1 available)
  audio_session 0.1.25 (0.2.4 available)
  build_runner 2.17.1 (2.17.2 available)
  camera_android_camerax 0.7.6+4 (0.7.6+5 available)
  camera_windows 0.2.6 (0.3.1 available)
  cli_util 0.4.2 (0.6.2 available)
  cross_file 0.3.5+5 (0.4.1 available)
  cupertino_icons 1.0.9 (2.0.0 available)
  dbus 0.7.15 (0.8.1 available)
  device_info_plus 11.5.0 (13.3.0 available)
  device_info_plus_platform_interface 7.0.3 (8.1.0 available)
  file_picker 10.3.10 (13.6.3 available)
  flutter_lints 4.0.0 (6.0.0 available)
  flutter_local_notifications 18.0.1 (23.2.0 available)
  flutter_local_notifications_linux 5.0.0 (9.0.0 available)
  flutter_local_notifications_platform_interface 8.0.0 (13.0.0 available)
  flutter_map 7.0.2 (8.4.0 available)
  flutter_native_splash 2.4.4 (2.4.8 available)
  flutter_riverpod 2.6.1 (3.5.0 available)
  flutter_timezone 3.0.1 (5.1.1 available)
  geolocator 13.0.4 (14.2.0 available)
  geolocator_android 4.6.2 (5.3.1 available)
  geolocator_windows 0.2.5 (0.3.1 available)
  image 4.3.0 (4.14.0 available)
  image_picker_android 0.8.13+25 (0.8.13+26 available)
  jni 1.2.1 (1.3.0 available)
  jni_flutter 1.1.0 (1.1.1 available)
  jni_util 1.0.0 (1.0.1 available)
  just_audio 0.9.46 (0.10.6 available)
  latlong2 0.9.1 (0.10.1 available)
  lints 4.0.0 (6.1.0 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  material_ui 1.13.0 (1.14.0 available)
  mgrs_dart 2.0.0 (3.0.0 available)
  native_toolchain_c 0.19.6 (0.19.7 available)
  open_filex 4.7.0 (5.0.0 available)
  package_info_plus 8.3.1 (10.2.2 available)
  package_info_plus_platform_interface 3.2.1 (4.1.0 available)
  path_provider 2.1.6 (2.1.7 available)
  path_provider_android 2.3.1 (2.3.2 available)
  path_provider_foundation 2.6.0 (2.6.1 available)
  path_provider_linux 2.2.2 (2.2.3 available)
  path_provider_windows 2.3.0 (2.3.1 available)
  permission_handler 11.4.0 (13.1.1 available)
  permission_handler_android 12.1.0 (14.2.1 available)
  petitparser 7.3.0 (7.4.0 available)
  proj4dart 2.1.0 (3.0.1 available)
  record 6.2.1 (7.2.0 available)
  record_android 1.5.2 (2.3.0 available)
  record_ios 1.2.1 (2.1.1 available)
  record_linux 1.3.1 (2.2.0 available)
  record_macos 1.2.2 (2.1.1 available)
  record_platform_interface 1.6.0 (2.2.0 available)
  record_web 1.3.0 (2.2.1 available)
  record_windows 1.0.7 (2.4.0 available)
  riverpod 2.6.1 (3.5.0 available)
  share_plus 10.1.4 (13.3.1 available)
  share_plus_platform_interface 5.0.2 (7.2.0 available)
  sqlite3 3.9.3 (3.9.4 available)
  sqlite3_flutter_libs 0.5.42 (0.6.0+eol available)
  test_api 0.7.14 (0.7.16 available)
  timezone 0.9.4 (0.11.2 available)
  unicode 0.3.1 (1.1.9 available)
  win32 5.15.0 (6.4.0 available)
  win32_registry 2.1.0 (3.0.3 available)
  xml 6.6.1 (7.4.0 available)
Got dependencies!
68 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

Результат: ok



## prepare: analyze

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 71.1s)
```

Результат: ok



## check

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 5.6s)
```

Результат: ok

> dart.bat run tools/audit/libmap.dart
```
$ $cmdline
modified: 47, new: 1, deleted: 0
report: D:\polyrutina\tools\audit/libmap.md
```

Результат: ok

> dart.bat run tools/audit/links.dart
```
$ $cmdline
broken links: 0, missing paths: 0
report: D:\polyrutina/tools/audit/links.md
```

Результат: ok



## quarantine

> dart.bat run tools/audit/test.dart
```
$ $cmdline
ledger sync: 1 added, 0 removed (tools/audit/test.md)
Auditing 16 file(s), 300s timeout each...
  [1/16] test\architecture\feature_boundaries_test.dart ... ok
  [2/16] test\core\application\providers_test.dart ... ok
  [3/16] test\core\data\atomic_json_test.dart ... ok
  [4/16] test\features\export_import\presentation\incoming_archive_handler_test.dart ... ok
  [5/16] test\features\fields\data\json_field_repository_test.dart ... ok
  [6/16] test\features\routines\application\providers_test.dart ... ok
  [7/16] test\features\routines\data\json_routine_repository_test.dart ... ok
  [8/16] test\features\routines\domain\routine_transitions_test.dart ... ok
  [9/16] test\features\settings\data\theme_store_test.dart ... ok
  [10/16] test\features\settings\presentation\rubka_language_menu_test.dart ... ok
  [11/16] test\features\settings\presentation\rubka_scale_slider_test.dart ... ok
  [12/16] test\features\traces\data\json_trace_repository_test.dart ... ok
  [13/16] test\features\traces\trace_media_cleanup_test.dart ... ok
  [14/16] test\shared\presentation\duration_picker_test.dart ... ok
  [15/16] test\shared\presentation\link_text_test.dart ... ok
  [16/16] test\shared\presentation\media_viewer_test.dart ... ok

16 ok, 0 invalid.
```

Результат: ok



## build: windows

> dart.bat run tools/build.dart win
```
$ $cmdline
 вЂў version bumped: 0.1.3+25
> flutter.bat clean
Deleting build...                                               
Deleting build...                                                1Р’В 620ms
Deleting .dart_tool...                                              25ms
Deleting ephemeral...                                                3ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                                3ms
Deleting .flutter-plugins-dependencies...                            0ms
Failed to remove D:\polyrutina\build. A background process (e.g. Gradle daemon or Java) is locking files in the directory.
To automatically stop Gradle daemons during clean, run:
  flutter clean --stop-gradle
Or manually stop daemons:
  cd android && ./gradlew --stop
> flutter.bat pub get
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.8.3 available)
  audio_session 0.1.25 (0.2.4 available)
  build_runner 2.17.1 (2.17.2 available)
  camera_android_camerax 0.7.6+4 (0.7.6+5 available)
  camera_windows 0.2.6 (0.3.1 available)
  cli_util 0.4.2 (0.6.2 available)
  cross_file 0.3.5+5 (0.4.1 available)
  cupertino_icons 1.0.9 (2.0.0 available)
  dbus 0.7.15 (0.8.1 available)
  device_info_plus 11.5.0 (13.3.0 available)
  device_info_plus_platform_interface 7.0.3 (8.1.0 available)
  file_picker 10.3.10 (13.6.3 available)
  flutter_lints 4.0.0 (6.0.0 available)
  flutter_local_notifications 18.0.1 (23.2.0 available)
  flutter_local_notifications_linux 5.0.0 (9.0.0 available)
  flutter_local_notifications_platform_interface 8.0.0 (13.0.0 available)
  flutter_map 7.0.2 (8.4.0 available)
  flutter_native_splash 2.4.4 (2.4.8 available)
  flutter_riverpod 2.6.1 (3.5.0 available)
  flutter_timezone 3.0.1 (5.1.1 available)
  geolocator 13.0.4 (14.2.0 available)
  geolocator_android 4.6.2 (5.3.1 available)
  geolocator_windows 0.2.5 (0.3.1 available)
  image 4.3.0 (4.15.1 available)
  image_picker_android 0.8.13+25 (0.8.13+26 available)
  jni 1.2.1 (1.3.0 available)
  jni_flutter 1.1.0 (1.1.1 available)
  jni_util 1.0.0 (1.0.1 available)
  just_audio 0.9.46 (0.10.6 available)
  latlong2 0.9.1 (0.10.1 available)
  lints 4.0.0 (6.1.0 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  material_ui 1.13.0 (1.14.0 available)
  mgrs_dart 2.0.0 (3.0.0 available)
  native_toolchain_c 0.19.6 (0.19.7 available)
  open_filex 4.7.0 (5.0.0 available)
  package_info_plus 8.3.1 (10.2.2 available)
  package_info_plus_platform_interface 3.2.1 (4.1.0 available)
  path_provider 2.1.6 (2.1.7 available)
  path_provider_android 2.3.1 (2.3.2 available)
  path_provider_foundation 2.6.0 (2.6.1 available)
  path_provider_linux 2.2.2 (2.2.3 available)
  path_provider_windows 2.3.0 (2.3.1 available)
  permission_handler 11.4.0 (13.1.1 available)
  permission_handler_android 12.1.0 (14.2.1 available)
  petitparser 7.3.0 (7.4.0 available)
  proj4dart 2.1.0 (3.0.1 available)
  record 6.2.1 (7.2.0 available)
  record_android 1.5.2 (2.3.0 available)
  record_ios 1.2.1 (2.1.1 available)
  record_linux 1.3.1 (2.2.0 available)
  record_macos 1.2.2 (2.1.1 available)
  record_platform_interface 1.6.0 (2.2.0 available)
  record_web 1.3.0 (2.2.1 available)
  record_windows 1.0.7 (2.4.0 available)
  riverpod 2.6.1 (3.5.0 available)
  share_plus 10.1.4 (13.3.1 available)
  share_plus_platform_interface 5.0.2 (7.2.0 available)
  sqlite3 3.9.3 (3.9.4 available)
  sqlite3_flutter_libs 0.5.42 (0.6.0+eol available)
  test_api 0.7.14 (0.7.16 available)
  timezone 0.9.4 (0.11.2 available)
  unicode 0.3.1 (1.1.9 available)
  win32 5.15.0 (6.4.0 available)
  win32_registry 2.1.0 (3.0.3 available)
  xml 6.6.1 (7.4.0 available)
Got dependencies!
68 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
> flutter.bat analyze
Analyzing polyrutina...                                         
No issues found! (ran in 13.2s)
> flutter.bat build windows --release
Building Windows application...                                 
Building Windows application...                                   392,3s
LINK : fatal error LNK1104: РїС—Р…РїС—Р… РіВ¤В РїС—Р…РїС—Р…РїС—Р…РїС—Р… РїС—Р…РїС—Р…РїС—Р…РїС—Р…РїС—Р…РїС—Р… РґВ В©РїС—Р… "D:\polyrutina\build\windows\x64\runner\Release\polyrutina.exe" [D:\polyrutina\build\windows\x64\runner\polyrutina.vcxproj]
Build process failed.
```

Результат: FAIL (exit 1)



## build: android

> dart.bat run tools/build.dart apk --no-prep --no-bump
```
$ $cmdline
> flutter.bat build apk --release
Running Gradle task 'assembleRelease'...                        
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 11380 bytes (99.3% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Font asset "CupertinoIcons.ttf" was tree-shaken, reducing it from 257628 to 844 bytes (99.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                          817,3s
РІв‚¬С™ Built build\app\outputs\flutter-apk\app-release.apk (70.6MB)
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, package_info_plus, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
 вЂў apk renamed: build/app/outputs/flutter-apk/polyx-0.1.3.25.apk
```

Результат: ok



## full summary

- **prepare: clean**: ok
- **prepare: pub get**: ok
- **prepare: analyze**: ok
- **check**: ok
- **quarantine**: ok
- **build: windows**: **FAIL**
- **build: android**: ok

**exit code: 1**

---

# go.dart: `build`

_запуск: 2026-12-27T07:56:21.180837_


## build: windows

> dart.bat run tools/build.dart win
```
$ $cmdline
 вЂў version bumped: 0.1.3+26
> flutter.bat clean
Deleting build...                                                  12,8s
Deleting .dart_tool...                                             106ms
Deleting ephemeral...                                                3ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                               24ms
Deleting ephemeral...                                               16ms
Deleting .flutter-plugins-dependencies...                            0ms
> flutter.bat pub get
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.8.3 available)
  audio_session 0.1.25 (0.2.4 available)
  build_runner 2.17.1 (2.17.2 available)
  camera_android_camerax 0.7.6+4 (0.7.6+5 available)
  camera_windows 0.2.6 (0.3.1 available)
  cli_util 0.4.2 (0.6.2 available)
  cross_file 0.3.5+5 (0.4.1 available)
  cupertino_icons 1.0.9 (2.0.0 available)
  dbus 0.7.15 (0.8.1 available)
  device_info_plus 11.5.0 (13.3.0 available)
  device_info_plus_platform_interface 7.0.3 (8.1.0 available)
  file_picker 10.3.10 (13.6.3 available)
  flutter_lints 4.0.0 (6.0.0 available)
  flutter_local_notifications 18.0.1 (23.2.0 available)
  flutter_local_notifications_linux 5.0.0 (9.0.0 available)
  flutter_local_notifications_platform_interface 8.0.0 (13.0.0 available)
  flutter_map 7.0.2 (8.4.0 available)
  flutter_native_splash 2.4.4 (2.4.8 available)
  flutter_riverpod 2.6.1 (3.5.0 available)
  flutter_timezone 3.0.1 (5.1.1 available)
  geolocator 13.0.4 (14.2.0 available)
  geolocator_android 4.6.2 (5.3.1 available)
  geolocator_windows 0.2.5 (0.3.1 available)
  image 4.3.0 (4.15.1 available)
  image_picker_android 0.8.13+25 (0.8.13+26 available)
  jni 1.2.1 (1.3.0 available)
  jni_flutter 1.1.0 (1.1.1 available)
  jni_util 1.0.0 (1.0.1 available)
  just_audio 0.9.46 (0.10.6 available)
  latlong2 0.9.1 (0.10.1 available)
  lints 4.0.0 (6.1.0 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  material_ui 1.13.0 (1.14.0 available)
  mgrs_dart 2.0.0 (3.0.0 available)
  native_toolchain_c 0.19.6 (0.19.7 available)
  open_filex 4.7.0 (5.0.0 available)
  package_info_plus 8.3.1 (10.2.2 available)
  package_info_plus_platform_interface 3.2.1 (4.1.0 available)
  path_provider 2.1.6 (2.1.7 available)
  path_provider_android 2.3.1 (2.3.2 available)
  path_provider_foundation 2.6.0 (2.6.1 available)
  path_provider_linux 2.2.2 (2.2.3 available)
  path_provider_windows 2.3.0 (2.3.1 available)
  permission_handler 11.4.0 (13.1.1 available)
  permission_handler_android 12.1.0 (14.2.1 available)
  petitparser 7.3.0 (7.4.0 available)
  proj4dart 2.1.0 (3.0.1 available)
  record 6.2.1 (7.2.0 available)
  record_android 1.5.2 (2.3.0 available)
  record_ios 1.2.1 (2.1.1 available)
  record_linux 1.3.1 (2.2.0 available)
  record_macos 1.2.2 (2.1.1 available)
  record_platform_interface 1.6.0 (2.2.0 available)
  record_web 1.3.0 (2.2.1 available)
  record_windows 1.0.7 (2.4.0 available)
  riverpod 2.6.1 (3.5.0 available)
  share_plus 10.1.4 (13.3.1 available)
  share_plus_platform_interface 5.0.2 (7.2.0 available)
  sqlite3 3.9.3 (3.9.4 available)
  sqlite3_flutter_libs 0.5.42 (0.6.0+eol available)
  test_api 0.7.14 (0.7.16 available)
  timezone 0.9.4 (0.11.2 available)
  unicode 0.3.1 (1.1.9 available)
  win32 5.15.0 (6.4.0 available)
  win32_registry 2.1.0 (3.0.3 available)
  xml 6.6.1 (7.4.0 available)
Got dependencies!
68 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
> flutter.bat analyze
Analyzing polyrutina...                                         

   info - Statements in a for should be enclosed in a block. Try wrapping the statement in a block - tools\audit\libmap.dart:222:24 - curly_braces_in_flow_control_structures

1 issue found. (ran in 77.9s)
```

Результат: FAIL (exit 1)



## build: android

> dart.bat run tools/build.dart apk --no-prep --no-bump
```
$ $cmdline
> flutter.bat build apk --release
Running Gradle task 'assembleRelease'...                        
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 11380 bytes (99.3% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Font asset "CupertinoIcons.ttf" was tree-shaken, reducing it from 257628 to 844 bytes (99.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                          776,4s
РІв‚¬С™ Built build\app\outputs\flutter-apk\app-release.apk (70.6MB)
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, package_info_plus, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
 вЂў apk renamed: build/app/outputs/flutter-apk/polyx-0.1.3.26.apk
```

Результат: ok



**exit code: 1**
