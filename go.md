
---

# go.dart: `full`

_запуск: 2026-12-23T23:05:17.506861_


## full: prepare

> flutter.bat clean
```
$ $cmdline
Deleting .dart_tool...                                              19ms
Deleting ephemeral...                                                3ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                               15ms
Deleting .flutter-plugins-dependencies...                            0ms
```

Результат: ok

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
  sqlite3_flutter_libs 0.5.42 (0.6.0+eol available)
  test_api 0.7.14 (0.7.16 available)
  timezone 0.9.4 (0.11.2 available)
  unicode 0.3.1 (1.1.9 available)
  win32 5.15.0 (6.4.0 available)
  win32_registry 2.1.0 (3.0.3 available)
  xml 6.6.1 (7.2.0 available)
Got dependencies!
64 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

Результат: ok

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 40.1s)
```

Результат: ok



## full: check

> flutter.bat analyze
```
$ $cmdline
Analyzing polyrutina...                                         
No issues found! (ran in 5.4s)
```

Результат: ok

> dart.bat run tools/audit/libmap.dart
```
$ $cmdline
modified: 23, new: 0, deleted: 0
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



## full: quarantine

> dart.bat run tools/audit/test.dart
```
$ $cmdline
Auditing 19 file(s), 300s timeout each...
  [1/19] test\architecture\feature_boundaries_test.dart ... ok
  [2/19] test\core\application\providers_test.dart ... ok
  [3/19] test\core\data\atomic_json_test.dart ... ok
  [4/19] test\features\export_import\application\journal_archive_format_test.dart ... ok
  [5/19] test\features\export_import\presentation\incoming_archive_handler_test.dart ... ok
  [6/19] test\features\fields\data\json_field_repository_test.dart ... ok
  [7/19] test\features\routines\application\providers_test.dart ... ok
  [8/19] test\features\routines\data\json_routine_repository_test.dart ... ok
  [9/19] test\features\routines\domain\routine_transitions_test.dart ... ok
  [10/19] test\features\settings\data\theme_store_test.dart ... ok
  [11/19] test\features\settings\defaults_localization_test.dart ... failed
  [12/19] test\features\settings\presentation\rubka_columns_test.dart ... failed
  [13/19] test\features\settings\presentation\rubka_language_menu_test.dart ... ok
  [14/19] test\features\settings\presentation\rubka_scale_slider_test.dart ... ok
  [15/19] test\features\traces\data\json_trace_repository_test.dart ... ok
  [16/19] test\features\traces\trace_media_cleanup_test.dart ... ok
  [17/19] test\shared\presentation\duration_picker_test.dart ... ok
  [18/19] test\shared\presentation\link_text_test.dart ... ok
  [19/19] test\shared\presentation\media_viewer_test.dart ... ok

17 ok, 2 invalid.
  invalid: test\features\settings\defaults_localization_test.dart (failed: 00:00 +0: loading D:/polyrutina/test/features/settings/defaults_localization_test.dart                                  вЂ¦)
  invalid: test\features\settings\presentation\rubka_columns_test.dart (failed: 00:00 +0: loading D:/polyrutina/test/features/settings/presentation/rubka_columns_test.dart                             вЂ¦)

Moving 2 file(s) to test/_invalid/...
  moved: test\features\settings\defaults_localization_test.dart -> test/_invalid\features\settings\defaults_localization_test_._dart
  output: test/_invalid\features\settings\defaults_localization_test_._dart.txt
  moved: test\features\settings\presentation\rubka_columns_test.dart -> test/_invalid\features\settings\presentation\rubka_columns_test_._dart
  output: test/_invalid\features\settings\presentation\rubka_columns_test_._dart.txt
```

Результат: ok



## full: build

> dart.bat run tools/build.dart
```
$ $cmdline
 вЂў version bumped: 0.1.3+20
> flutter.bat clean
Deleting build...                                                   35ms
Deleting .dart_tool...                                              22ms
Deleting ephemeral...                                                3ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                8ms
Deleting ephemeral...                                               10ms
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
No issues found! (ran in 20.2s)
> flutter.bat build windows --release
Building Windows application...                                 
Building Windows application...                                   386,0s
D:\polyrutina\windows\flutter\ephemeral\.plugin_symlinks\sqlite3_flutter_libs\windows\sqlite3_flutter.c(2,10): error C1083: РїС—Р…РїС—Р… РіВ¤В РїС—Р…РїС—Р…РїС—Р…РїС—Р… РїС—Р…РїС—Р…РїС—Р…РїС—Р…РїС—Р…РїС—Р… РґВ В©РїС—Р… РїС—Р…РїС—Р…РїС—Р…РїС—Р…Р·ТђВ­РїС—Р…РїС—Р…: sqlite3.c: No such file or directory, [D:\polyrutina\build\windows\x64\plugins\sqlite3_flutter_libs\sqlite3.vcxproj]
Build process failed.
> flutter.bat build apk --release
Running Gradle task 'assembleRelease'...                        
Font asset "CupertinoIcons.ttf" was tree-shaken, reducing it from 257628 to 844 bytes (99.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 21740 bytes (98.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                          783,3s
РІв‚¬С™ Built build\app\outputs\flutter-apk\app-release.apk (70.5MB)
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, package_info_plus, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
 вЂў apk renamed: build/app/outputs/flutter-apk/polyx-0.1.3.20.apk
```

Результат: FAIL (exit 1)



## full summary

- **prepare**: ok
- **check**: ok
- **quarantine**: ok
- **build**: **FAIL**

**exit code: 1**
