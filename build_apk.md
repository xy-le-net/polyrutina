# build_apk.md

## 2026-12-21 12:06 — 0.1.3+14 —  • success

### flutter clean
```
Deleting build...                                                  12,8s
Deleting .dart_tool...                                             119ms
Deleting ephemeral...                                                2ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                               16ms
Deleting .flutter-plugins-dependencies...                            0ms
```

### flutter pub get
```
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.7.1 available)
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
  image 4.3.0 (4.13.1 available)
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

### flutter analyze
```
Analyzing polyrutina...                                         
No issues found! (ran in 26.5s)
```

### flutter build apk --release
```
Running Gradle task 'assembleRelease'...                        
Font asset "CupertinoIcons.ttf" was tree-shaken, reducing it from 257628 to 844 bytes (99.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 24848 bytes (98.5% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                          699,4s
в€љ Built build\app\outputs\flutter-apk\app-release.apk (70.5MB)
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, package_info_plus, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
```

## 2026-12-21 09:01 — 0.1.3+13 —  • success

### flutter clean
```
Deleting build...                                                   30ms
Deleting .dart_tool...                                              17ms
Deleting ephemeral...                                                6ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                                3ms
Deleting .flutter-plugins-dependencies...                            1ms
```

### flutter pub get
```
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.7.1 available)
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
  image 4.3.0 (4.13.1 available)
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

### flutter analyze
```
Analyzing polyrutina...                                         
No issues found! (ran in 10.8s)
```

### flutter build apk --release
```
Running Gradle task 'assembleRelease'...                        
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 24848 bytes (98.5% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Font asset "CupertinoIcons.ttf" was tree-shaken, reducing it from 257628 to 844 bytes (99.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                          676,2s
в€љ Built build\app\outputs\flutter-apk\app-release.apk (70.5MB)
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, package_info_plus, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
```

## 2026-12-21 00:34 — 0.1.3+1 —  • success

### flutter clean
```
Deleting build...                                                   27ms
Deleting .dart_tool...                                              29ms
Deleting ephemeral...                                                3ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                                3ms
Deleting .flutter-plugins-dependencies...                            0ms
```

### flutter pub get
```
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.7.1 available)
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
  image 4.3.0 (4.13.1 available)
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

### flutter analyze
```
Analyzing polyrutina...                                         
No issues found! (ran in 18.8s)
```

### flutter build apk --release
```
Running Gradle task 'assembleRelease'...                        
Font asset "CupertinoIcons.ttf" was tree-shaken, reducing it from 257628 to 844 bytes (99.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 24848 bytes (98.5% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                          797,0s
в€љ Built build\app\outputs\flutter-apk\app-release.apk (70.5MB)
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, package_info_plus, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
```

## 2026-12-20 18:51 — 0.1.3+11 —  • failed (-1)

### flutter clean
```
Deleting build...                                                   25ms
Deleting .dart_tool...                                              15ms
Deleting ephemeral...                                                3ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                                3ms
Deleting .flutter-plugins-dependencies...                            0ms
```

### flutter pub get
```
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.7.1 available)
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
  image 4.3.0 (4.13.1 available)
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
62 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

### flutter analyze
```
Analyzing polyrutina...                                         

  error - The getter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - lib\features\export_import\presentation\report.dart:446:13 - undefined_getter
  error - The getter 'noticeBeforeSec' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeBeforeSec', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeBeforeSec' - lib\features\export_import\presentation\report.dart:449:30 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - lib\features\routines\presentation\routine_block_view.dart:339:35 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - lib\features\routines\presentation\routine_block_view.dart:341:36 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - lib\features\routines\presentation\routine_block_view.dart:353:27 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - lib\features\routines\presentation\routine_card.dart:279:25 - undefined_getter
  error - The getter 'noticeBeforeSec' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeBeforeSec', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeBeforeSec' - lib\features\routines\presentation\routine_card.dart:279:39 - undefined_getter
  error - The method 'clearNotice' isn't defined for the type 'RoutineLayer'. Try correcting the name to the name of an existing method, or defining a method named 'clearNotice' - lib\features\routines\presentation\routine_card.dart:285:26 - undefined_method
  error - The method 'setNotice' isn't defined for the type 'RoutineLayer'. Try correcting the name to the name of an existing method, or defining a method named 'setNotice' - lib\features\routines\presentation\routine_card.dart:288:24 - undefined_method
  error - The method 'clearNotice' isn't defined for the type 'RoutineLayer'. Try correcting the name to the name of an existing method, or defining a method named 'clearNotice' - lib\features\routines\presentation\routine_card.dart:294:24 - undefined_method
  error - The getter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - lib\features\routines\presentation\routine_card.dart:464:40 - undefined_getter

11 issues found. (ran in 12.9s)
```

### flutter build apk --release
```
 • (skipped: prep step failed)
```

## 2026-12-20 07:08 — 0.1.3+10 —  • failed (-1)

### flutter clean
```
Deleting build...                                                   9,4s
Deleting .dart_tool...                                              66ms
Deleting ephemeral...                                                3ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                4ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                               18ms
Deleting .flutter-plugins-dependencies...                            0ms
```

### flutter pub get
```
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.7.1 available)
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
  image 4.3.0 (4.13.1 available)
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
62 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

### flutter analyze
```
Analyzing polyrutina...                                         

  error - The getter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - lib\features\export_import\presentation\report.dart:446:13 - undefined_getter
  error - The getter 'noticeBeforeSec' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeBeforeSec', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeBeforeSec' - lib\features\export_import\presentation\report.dart:449:30 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - lib\features\routines\presentation\routine_block_view.dart:339:35 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - lib\features\routines\presentation\routine_block_view.dart:341:36 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - lib\features\routines\presentation\routine_block_view.dart:353:27 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - lib\features\routines\presentation\routine_card.dart:279:25 - undefined_getter
  error - The getter 'noticeBeforeSec' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeBeforeSec', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeBeforeSec' - lib\features\routines\presentation\routine_card.dart:279:39 - undefined_getter
  error - The method 'clearNotice' isn't defined for the type 'RoutineLayer'. Try correcting the name to the name of an existing method, or defining a method named 'clearNotice' - lib\features\routines\presentation\routine_card.dart:285:26 - undefined_method
  error - The method 'setNotice' isn't defined for the type 'RoutineLayer'. Try correcting the name to the name of an existing method, or defining a method named 'setNotice' - lib\features\routines\presentation\routine_card.dart:288:24 - undefined_method
  error - The method 'clearNotice' isn't defined for the type 'RoutineLayer'. Try correcting the name to the name of an existing method, or defining a method named 'clearNotice' - lib\features\routines\presentation\routine_card.dart:294:24 - undefined_method
  error - The getter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - lib\features\routines\presentation\routine_card.dart:464:40 - undefined_getter
  error - The getter 'noticeBeforeSec' isn't defined for the type 'ParsedRoutine'. Try importing the library that defines 'noticeBeforeSec', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeBeforeSec' - test\features\export_import\domain\import_manifest_test.dart:97:16 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'ParsedRoutine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - test\features\export_import\domain\import_manifest_test.dart:98:16 - undefined_getter
  error - The getter 'noticeBeforeSec' isn't defined for the type 'ParsedRoutine'. Try importing the library that defines 'noticeBeforeSec', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeBeforeSec' - test\features\export_import\domain\import_manifest_test.dart:105:16 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'ParsedRoutine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - test\features\export_import\domain\import_manifest_test.dart:106:16 - undefined_getter
  error - The getter 'noticeBeforeSec' isn't defined for the type 'ParsedRoutine'. Try importing the library that defines 'noticeBeforeSec', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeBeforeSec' - test\features\export_import\domain\import_manifest_test.dart:113:16 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'ParsedRoutine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - test\features\export_import\domain\import_manifest_test.dart:114:16 - undefined_getter
  error - The getter 'noticeBeforeSec' isn't defined for the type 'ParsedRoutine'. Try importing the library that defines 'noticeBeforeSec', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeBeforeSec' - test\features\export_import\domain\import_manifest_test.dart:119:16 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'ParsedRoutine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - test\features\export_import\domain\import_manifest_test.dart:120:16 - undefined_getter
  error - The getter 'noticeBeforeSec' isn't defined for the type 'ParsedRoutine'. Try importing the library that defines 'noticeBeforeSec', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeBeforeSec' - test\features\export_import\domain\import_manifest_test.dart:125:16 - undefined_getter
  error - The getter 'noticeSet' isn't defined for the type 'ParsedRoutine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing getter, or defining a getter or field named 'noticeSet' - test\features\export_import\domain\import_manifest_test.dart:126:16 - undefined_getter
  error - The setter 'noticeSet' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeSet', correcting the name to the name of an existing setter, or defining a setter or field named 'noticeSet' - test\features\routines\routine_notice_test.dart:14:9 - undefined_setter
  error - The setter 'noticeBeforeSec' isn't defined for the type 'Routine'. Try importing the library that defines 'noticeBeforeSec', correcting the name to the name of an existing setter, or defining a setter or field named 'noticeBeforeSec' - test\features\routines\routine_notice_test.dart:15:9 - undefined_setter
   info - Use 'const' for final variables initialized to a constant value. Try replacing 'final' with 'const' - tools\go.dart:93:3 - prefer_const_declarations

24 issues found. (ran in 62.6s)
```

### flutter build apk --release
```
 • (skipped: prep step failed)
```

## 2026-12-19 21:22 — 0.1.3+10 —  • success

### flutter clean
```
Deleting build...                                                  715ms
Deleting .dart_tool...                                              43ms
Deleting ephemeral...                                                3ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                                4ms
Deleting ephemeral...                                               17ms
Deleting .flutter-plugins-dependencies...                            0ms
```

### flutter pub get
```
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.7.1 available)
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
  image 4.3.0 (4.13.1 available)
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
62 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

### flutter analyze
```
Analyzing polyrutina...                                         
No issues found! (ran in 80.5s)
```

### flutter build apk --release
```
Running Gradle task 'assembleRelease'...                        
Font asset "CupertinoIcons.ttf" was tree-shaken, reducing it from 257628 to 844 bytes (99.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 24472 bytes (98.5% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                          834,1s
в€љ Built build\app\outputs\flutter-apk\app-release.apk (70.4MB)
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
```

## 2026-12-19 16:38 — 0.1.3+10 —  • success

### flutter clean
```
Deleting build...                                                2В 804ms
Deleting .dart_tool...                                              38ms
Deleting ephemeral...                                                7ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                4ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                               20ms
Deleting .flutter-plugins-dependencies...                            0ms
```

### flutter pub get
```
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.7.1 available)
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
  image 4.3.0 (4.13.1 available)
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
62 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

### flutter build apk --release
```
Running Gradle task 'assembleRelease'...                        
Font asset "CupertinoIcons.ttf" was tree-shaken, reducing it from 257628 to 844 bytes (99.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 19008 bytes (98.8% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                         1171,4s
в€љ Built build\app\outputs\flutter-apk\app-release.apk (70.4MB)
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
```

## 2026-12-19 05:44 — 0.1.3+9 —  • success

### flutter clean
```
Deleting build...                                               
Deleting build...                                                   4,9s
Deleting .dart_tool...                                              46ms
Deleting ephemeral...                                                3ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                4ms
Deleting ephemeral...                                                2ms
Deleting ephemeral...                                               15ms
Deleting .flutter-plugins-dependencies...                            0ms
Failed to remove D:\polyrutina\build. A background process (e.g. Gradle daemon or Java) is locking files in the directory.
To automatically stop Gradle daemons during clean, run:
  flutter clean --stop-gradle
Or manually stop daemons:
  cd android && ./gradlew --stop
```

### flutter pub get
```
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.7.1 available)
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
  image 4.3.0 (4.13.1 available)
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
62 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

### flutter build apk --release
```
[1/1] Android SDK
  в”њв”Ђ [1/6] android-arm-profile/windows-x64                       2В 349ms
  в”њв”Ђ [2/6] android-arm-release/windows-x64                       1В 592ms
  в”њв”Ђ [3/6] android-arm64-profile/windows-x64                     1В 787ms
  в”њв”Ђ [4/6] android-arm64-release/windows-x64                     1В 726ms
  в”њв”Ђ [5/6] android-x64-profile/windows-x64                       1В 800ms
  в””в”Ђ [6/6] android-x64-release/windows-x64                       1В 606ms
Running Gradle task 'assembleRelease'...                        
Font asset "CupertinoIcons.ttf" was tree-shaken, reducing it from 257628 to 844 bytes (99.7% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Font asset "MaterialIcons-Regular.otf" was tree-shaken, reducing it from 1645184 to 12084 bytes (99.3% reduction). Tree-shaking can be disabled by providing the --no-tree-shake-icons flag when building your app.
Running Gradle task 'assembleRelease'...                          808,0s
в€љ Built build\app\outputs\flutter-apk\app-release.apk (70.3MB)
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
```

## 2026-12-18 22:33 — 0.1.3+8 —  • failed (1)

### flutter clean
```
Deleting build...                                                  12,2s
Deleting .dart_tool...                                             218ms
Deleting ephemeral...                                                2ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                                3ms
Deleting ephemeral...                                               30ms
Deleting .flutter-plugins-dependencies...                            0ms
```

### flutter pub get
```
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.7.1 available)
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
  image 4.3.0 (4.13.1 available)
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
62 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
```

### flutter build apk --release
```
Running Gradle task 'assembleRelease'...                        
Running Gradle task 'assembleRelease'...                          467,8s
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
Unhandled exception:
By default, this package downloads a pre-compiled SQLite library.
This failed (attepted to download https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-3.9.3/libsqlite3.arm64.android.so).
This looks like a certificate issue. If you need to use proxies, note that HTTP_PROXY and related environment variables are respected.
Windows loads trusted certificates dynamically, which can cause issues in Dart (dartbug.com/52266).
Try running this command in PowerShell, and re-build your app afterwards: Invoke-WebRequest https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-3.9.3/libsqlite3.arm64.android.so
For alternatives to downloading SQLite, see https://pub.dev/documentation/sqlite3/latest/topics/hook-topic.html
Original cause: HandshakeException: Connection terminated during handshake

  Building assets for package:sqlite3 failed.
  build.dart returned with exit code: 255.
  To reproduce run:
  (cd C:\Users\shufl\AppData\Local\Pub\Cache\hosted\pub.dev\sqlite3-3.9.3\; C:\flutter\bin\cache\dart-sdk\bin\dart.exe --packages=D:\polyrutina\.dart_tool\package_config.json D:\polyrutina\.dart_tool\hooks_runner\sqlite3\18fea6a927\hook.dill --config=D:\polyrutina\.dart_tool\hooks_runner\sqlite3\18fea6a927\input.json )
  stderr:
  Unhandled exception:
By default, this package downloads a pre-compiled SQLite library.
This failed (attepted to download https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-3.9.3/libsqlite3.arm64.android.so).
This looks like a certificate issue. If you need to use proxies, note that HTTP_PROXY and related environment variables are respected.
Windows loads trusted certificates dynamically, which can cause issues in Dart (dartbug.com/52266).
Try running this command in PowerShell, and re-build your app afterwards: Invoke-WebRequest https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-3.9.3/libsqlite3.arm64.android.so
For alternatives to downloading SQLite, see https://pub.dev/documentation/sqlite3/latest/topics/hook-topic.html
Original cause: HandshakeException: Connection terminated during handshake

  stdout:


Target build_hooks failed: Error: Building native assets failed. See the logs for more details.


FAILURE: Build failed with an exception.

* What went wrong:
Execution failed for task ':app:compileFlutterBuildRelease' (registered by plugin 'com.android.internal.application').
> Process 'command 'C:\flutter\bin\flutter.bat'' finished with non-zero exit value 1

* Try:
> Run with --stacktrace option to get the stack trace.
> Run with --info or --debug option to get more log output.
> Run with --scan to get full insights from a Build Scan (powered by Develocity).
> Get more help at https://help.gradle.org.

BUILD FAILED in 7m 46s
Gradle task assembleRelease failed with exit code 1
```

## 2026-12-18 08:16 — 0.1.3+7 —  • failed (1)

### flutter clean
```

в”Њв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”ђ
в”‚ A new version of Flutter is available!                  в”‚
в”‚                                                         в”‚
в”‚ To update to the latest version, run "flutter upgrade". в”‚
в””в”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”Ђв”
Deleting build...                                               
Deleting build...                                                2В 732ms
Deleting .dart_tool...                                             159ms
Deleting ephemeral...                                                3ms
Deleting Generated.xcconfig...                                       2ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                6ms
Deleting ephemeral...                                                6ms
Deleting ephemeral...                                               34ms
Deleting .flutter-plugins-dependencies...                            0ms
Failed to remove D:\polyrutina\build. A background process (e.g. Gradle daemon or Java) is locking files in the directory.
To automatically stop Gradle daemons during clean, run:
  flutter clean --stop-gradle
Or manually stop daemons:
  cd android && ./gradlew --stop
```

### flutter pub get
```
Resolving dependencies...
Downloading packages...
  _fe_analyzer_shared 111.0.0 (112.0.0 available)
  analyzer 14.7.0 (14.8.0 available)
  archive 3.6.1 (4.7.1 available)
  audio_session 0.1.25 (0.2.4 available)
  build_runner 2.17.1 (2.17.2 available)
  camera_windows 0.2.6 (0.3.1 available)
  cli_util 0.4.2 (0.6.2 available)
  cross_file 0.3.5+5 (0.4.0 available)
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
  image 4.3.0 (4.13.1 available)
  just_audio 0.9.46 (0.10.6 available)
  latlong2 0.9.1 (0.10.1 available)
  lints 4.0.0 (6.1.0 available)
  material_color_utilities 0.13.0 (0.13.1 available)
  material_ui 1.13.0 (1.14.0 available)
  mgrs_dart 2.0.0 (3.0.0 available)
  open_filex 4.7.0 (5.0.0 available)
  permission_handler 11.4.0 (13.1.1 available)
  permission_handler_android 12.1.0 (14.2.1 available)
  proj4dart 2.1.0 (3.0.1 available)
  record 6.2.1 (7.2.0 available)
  record_android 1.5.2 (2.3.0 available)
  record_ios 1.2.1 (2.1.1 available)
  record_linux 1.3.1 (2.2.0 available)
  record_macos 1.2.2 (2.1.1 available)
  record_platform_interface 1.6.0 (2.2.0 available)
  record_web 1.3.0 (2.2.0 available)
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
53 packages have newer versions incompatible with dependency constraints.
Try `flutter pub outdated` for more information.
Waiting for another flutter command to release the Swift Package Manager lock...
```

### flutter build apk --release
```
Running Gradle task 'assembleRelease'...                        
Running Gradle task 'assembleRelease'...                          262,1s
WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP): device_info_plus, file_picker, flutter_timezone, record_android, share_plus
Future versions of Flutter will fail to build if your app uses plugins that apply KGP.

Please check the changelogs of these plugins and upgrade to a version that supports Built-in Kotlin.
If no such version exists, report the issue to the plugin. If necessary, here is a guide on filing
an issue against a plugin: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers#report-incompatible-kotlin-gradle-plugin-usage-to-plugin-authors

If you are a plugin author, please migrate your plugin to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-plugin-authors
lib/features/routines/presentation/routine_flags.dart:19:1: Error: The '===' operator is not supported.
=======
^
lib/features/routines/presentation/routine_flags.dart:19:4: Error: The '===' operator is not supported.
=======
   ^
lib/features/routines/presentation/routine_flags.dart:30:1: Error: The '===' operator is not supported.
=======
^
lib/features/routines/presentation/routine_flags.dart:30:4: Error: The '===' operator is not supported.
=======
   ^
lib/features/routines/presentation/routine_flags.dart:18:1: Error: Expected an identifier, but got '<<'.
Try inserting an identifier before '<<'.
<<<<<<< HEAD
^^
lib/features/routines/presentation/routine_flags.dart:18:3: Error: Expected an identifier, but got '<<'.
Try inserting an identifier before '<<'.
<<<<<<< HEAD
  ^^
lib/features/routines/presentation/routine_flags.dart:18:5: Error: Expected an identifier, but got '<<'.
Try inserting an identifier before '<<'.
<<<<<<< HEAD
    ^^
lib/features/routines/presentation/routine_flags.dart:18:9: Error: Expected '>' after this.
<<<<<<< HEAD
        ^^^^
lib/features/routines/presentation/routine_flags.dart:19:1: Error: Expected '[' before this.
=======
^^^
lib/features/routines/presentation/routine_flags.dart:19:4: Error: Expected an identifier, but got '==='.
Try inserting an identifier before '==='.
=======
   ^^^
lib/features/routines/presentation/routine_flags.dart:21:1: Error: Expected an identifier, but got '>>>'.
Try inserting an identifier before '>>>'.
>>>>>>> UI_wrx
^^^
lib/features/routines/presentation/routine_flags.dart:21:4: Error: Expected an identifier, but got '>>>'.
Try inserting an identifier before '>>>'.
>>>>>>> UI_wrx
   ^^^
lib/features/routines/presentation/routine_flags.dart:21:7: Error: Expected an identifier, but got '>'.
Try inserting an identifier before '>'.
>>>>>>> UI_wrx
      ^
lib/features/routines/presentation/routine_flags.dart:28:1: Error: Expected an identifier, but got '<<'.
Try inserting an identifier before '<<'.
<<<<<<< HEAD
^^
lib/features/routines/presentation/routine_flags.dart:28:3: Error: Expected an identifier, but got '<<'.
Try inserting an identifier before '<<'.
<<<<<<< HEAD
  ^^
lib/features/routines/presentation/routine_flags.dart:28:5: Error: Expected an identifier, but got '<<'.
Try inserting an identifier before '<<'.
<<<<<<< HEAD
    ^^
lib/features/routines/presentation/routine_flags.dart:28:9: Error: Expected '>' after this.
<<<<<<< HEAD
        ^^^^
lib/features/routines/presentation/routine_flags.dart:29:3: Error: Expected '[' before this.
  'flag.complex',
  ^^^^^^^^^^^^^^
lib/features/routines/presentation/routine_flags.dart:29:3: Error: Expected ',' before this.
  'flag.complex',
  ^^^^^^^^^^^^^^
lib/features/routines/presentation/routine_flags.dart:30:1: Error: Expected an identifier, but got '==='.
Try inserting an identifier before '==='.
=======
^^^
lib/features/routines/presentation/routine_flags.dart:30:7: Error: Expected an identifier, but got '='.
Try inserting an identifier before '='.
=======
      ^
lib/features/routines/presentation/routine_flags.dart:33:1: Error: Expected an identifier, but got '>>>'.
Try inserting an identifier before '>>>'.
>>>>>>> UI_wrx
^^^
lib/features/routines/presentation/routine_flags.dart:33:4: Error: Expected an identifier, but got '>>>'.
Try inserting an identifier before '>>>'.
>>>>>>> UI_wrx
   ^^^
lib/features/routines/presentation/routine_flags.dart:33:7: Error: Expected an identifier, but got '>'.
Try inserting an identifier before '>'.
>>>>>>> UI_wrx
      ^
lib/core/data/database.g.dart:1450:45: Error: Type 'JournalProjectionHealth' not found.
class $JournalProjectionHealthTable extends JournalProjectionHealth
                                            ^^^^^^^^^^^^^^^^^^^^^^^
lib/core/data/database.g.dart:1450:7: Error: The non-abstract class '$JournalProjectionHealthTable' is missing implementations for these members:
 - Table.blob
 - Table.boolean
 - Table.customConstraints
 - Table.customType
 - Table.dateTime
 - Table.dontWriteConstraints
 - Table.int64
 - Table.intEnum
 - Table.integer
 - Table.isStrict
 - Table.real
 - Table.sqliteAny
 - Table.tableName
 - Table.text
 - Table.textEnum
 - Table.withoutRowId
Try to either
 - provide an implementation,
 - inherit an implementation from a superclass or mixin,
 - mark the class as abstract, or
 - provide a 'noSuchMethod' implementation.
class $JournalProjectionHealthTable extends JournalProjectionHealth
      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:201:28: Context: 'Table.blob' is defined here.
  ColumnBuilder<Uint8List> blob() => _isGenerated();
                           ^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:172:23: Context: 'Table.boolean' is defined here.
  ColumnBuilder<bool> boolean() => _isGenerated();
                      ^^^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:105:20: Context: 'Table.customConstraints' is defined here.
  List<String> get customConstraints => [];
                   ^^^^^^^^^^^^^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:228:20: Context: 'Table.customType' is defined here.
  ColumnBuilder<T> customType<T extends Object>(UserDefinedSqlType<T> type) =>
                   ^^^^^^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:193:27: Context: 'Table.dateTime' is defined here.
  ColumnBuilder<DateTime> dateTime() => _isGenerated();
                          ^^^^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:35:12: Context: 'Table.dontWriteConstraints' is defined here.
  bool get dontWriteConstraints => false;
           ^^^^^^^^^^^^^^^^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:141:25: Context: 'Table.int64' is defined here.
  ColumnBuilder<BigInt> int64() => _isGenerated();
                        ^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:149:22: Context: 'Table.intEnum' is defined here.
  ColumnBuilder<int> intEnum<T extends Enum>() => _isGenerated();
                     ^^^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:124:22: Context: 'Table.integer' is defined here.
  ColumnBuilder<int> integer() => _isGenerated();
                     ^^^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:42:12: Context: 'Table.isStrict' is defined here.
  bool get isStrict => false;
           ^^^^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:209:25: Context: 'Table.real' is defined here.
  ColumnBuilder<double> real() => _isGenerated();
                        ^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:218:27: Context: 'Table.sqliteAny' is defined here.
  ColumnBuilder<DriftAny> sqliteAny() => _isGenerated();
                          ^^^^^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:26:15: Context: 'Table.tableName' is defined here.
  String? get tableName => null;
              ^^^^^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:157:25: Context: 'Table.text' is defined here.
  ColumnBuilder<String> text() => _isGenerated();
                        ^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:164:25: Context: 'Table.textEnum' is defined here.
  ColumnBuilder<String> textEnum<T extends Enum>() => _isGenerated();
                        ^^^^^^^^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/table.dart:30:12: Context: 'Table.withoutRowId' is defined here.
  bool get withoutRowId => false;
           ^^^^^^^^^^^^
lib/core/data/database.g.dart:1450:7: Error: 'Object' doesn't implement 'Table' so it can't be used with 'TableInfo<$JournalProjectionHealthTable, JournalProjectionHealthData>'.
 - 'Object' is from 'dart:core'.
 - 'Table' is from 'package:drift/src/dsl/dsl.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/dsl/dsl.dart').
 - 'TableInfo' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
 - '$JournalProjectionHealthTable' is from 'package:polyrutina/core/data/database.dart' ('lib/core/data/database.dart').
 - 'JournalProjectionHealthData' is from 'package:polyrutina/core/data/database.dart' ('lib/core/data/database.dart').
class $JournalProjectionHealthTable extends JournalProjectionHealth
      ^
lib/features/routines/presentation/routine_flags.dart:18:9: Error: 'HEAD' isn't a type.
<<<<<<< HEAD
        ^^^^
lib/features/routines/presentation/routine_flags.dart:19:1: Error: The string '===' isn't a user-definable operator.
=======
^^^
lib/features/routines/presentation/routine_flags.dart:19:7: Error: Expected ',' before this.
=======
      ^
lib/features/routines/presentation/routine_flags.dart:21:9: Error: Undefined name 'UI_wrx'.
>>>>>>> UI_wrx
        ^^^^^^
lib/features/routines/presentation/routine_flags.dart:19:7: Error: Not a constant expression.
=======
      ^
lib/features/routines/presentation/routine_flags.dart:28:9: Error: 'HEAD' isn't a type.
<<<<<<< HEAD
        ^^^^
lib/features/routines/presentation/routine_flags.dart:30:4: Error: Expected ',' before this.
=======
   ^^^
lib/features/routines/presentation/routine_flags.dart:30:4: Error: The string '===' isn't a user-definable operator.
=======
   ^^^
lib/features/routines/presentation/routine_flags.dart:33:9: Error: Undefined name 'UI_wrx'.
>>>>>>> UI_wrx
        ^^^^^^
lib/core/data/journal_repository.dart:488:9: Error: Type argument 'int?' doesn't conform to the bound 'Object' of the type variable 'T' on 'Variable'.
 - 'Object' is from 'dart:core'.
Try changing type arguments so that they conform to the bounds.
        Variable<int?>(existing.sourceId),
        ^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/expressions/variables.dart:8:22: Context: This is the type variable whose bound isn't conformed to.
final class Variable<T extends Object> extends Expression<T> {
                     ^
lib/core/data/journal_repository.dart:488:9: Error: A value of type 'Variable<int?>' can't be assigned to a variable of type 'Variable<Object>'.
 - 'Variable' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
 - 'Object' is from 'dart:core'.
        Variable<int?>(existing.sourceId),
        ^
lib/core/data/journal_repository.dart:522:55: Error: The argument type 'QueryRow' can't be assigned to the parameter type 'TypedResult'.
 - 'QueryRow' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
 - 'TypedResult' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
      final existing = await _existingFromConflictRow(row, originKey);
                                                      ^
lib/core/data/journal_repository.dart:549:36: Error: The argument type 'String' can't be assigned to the parameter type 'Expression<String?>'.
 - 'Expression' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
    final body = row.read<String?>('existing_body');
                                   ^
lib/core/data/journal_repository.dart:549:22: Error: Type argument 'String?' doesn't conform to the bound 'Object' of the type variable 'D' on 'TypedResult.read'.
 - 'Object' is from 'dart:core'.
 - 'TypedResult' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
Try changing type arguments so that they conform to the bounds.
    final body = row.read<String?>('existing_body');
                     ^
lib/core/data/journal_repository.dart:552:27: Error: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'.
 - 'Expression' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
        id: row.read<int>('existing_journal_id'),
                          ^
lib/core/data/journal_repository.dart:554:28: Error: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'.
 - 'Expression' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
        seq: row.read<int>('seq'),
                           ^
lib/core/data/journal_repository.dart:555:34: Error: The argument type 'String' can't be assigned to the parameter type 'Expression<int?>'.
 - 'Expression' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
        sourceId: row.read<int?>('existing_source_id'),
                                 ^
lib/core/data/journal_repository.dart:555:23: Error: Type argument 'int?' doesn't conform to the bound 'Object' of the type variable 'D' on 'TypedResult.read'.
 - 'Object' is from 'dart:core'.
 - 'TypedResult' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
Try changing type arguments so that they conform to the bounds.
        sourceId: row.read<int?>('existing_source_id'),
                      ^
lib/core/data/journal_repository.dart:556:29: Error: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'.
 - 'Expression' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
        time: row.read<int>('existing_time'),
                            ^
lib/core/data/journal_repository.dart:557:30: Error: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'.
 - 'Expression' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
        flags: row.read<int>('existing_flags'),
                             ^
lib/core/data/journal_repository.dart:558:29: Error: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'.
 - 'Expression' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
        type: row.read<int>('existing_type'),
                            ^
lib/core/data/journal_repository.dart:552:17: Error: The argument type 'int?' can't be assigned to the parameter type 'int'.
        id: row.read<int>('existing_journal_id'),
                ^
lib/core/data/journal_repository.dart:554:18: Error: The argument type 'int?' can't be assigned to the parameter type 'int'.
        seq: row.read<int>('seq'),
                 ^
lib/core/data/journal_repository.dart:556:19: Error: The argument type 'int?' can't be assigned to the parameter type 'int'.
        time: row.read<int>('existing_time'),
                  ^
lib/core/data/journal_repository.dart:557:20: Error: The argument type 'int?' can't be assigned to the parameter type 'int'.
        flags: row.read<int>('existing_flags'),
                   ^
lib/core/data/journal_repository.dart:558:19: Error: The argument type 'int?' can't be assigned to the parameter type 'int'.
        type: row.read<int>('existing_type'),
                  ^
lib/core/data/journal_repository.dart:563:37: Error: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'.
 - 'Expression' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
    final journalId = row.read<int>('existing_journal_id');
                                    ^
lib/core/data/journal_repository.dart:565:31: Error: The argument type 'int?' can't be assigned to the parameter type 'int'.
      return await _entryById(journalId);
                              ^
lib/core/data/journal_repository.dart:571:28: Error: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'.
 - 'Expression' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
        seq: row.read<int>('seq'),
                           ^
lib/core/data/journal_repository.dart:569:13: Error: The argument type 'int?' can't be assigned to the parameter type 'int'.
        id: journalId,
            ^
lib/core/data/journal_repository.dart:571:18: Error: The argument type 'int?' can't be assigned to the parameter type 'int'.
        seq: row.read<int>('seq'),
                 ^
lib/core/data/journal_repository.dart:846:9: Error: Type argument 'String?' doesn't conform to the bound 'Object' of the type variable 'T' on 'Variable'.
 - 'Object' is from 'dart:core'.
Try changing type arguments so that they conform to the bounds.
        Variable<String?>(action),
        ^
/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/expressions/variables.dart:8:22: Context: This is the type variable whose bound isn't conformed to.
final class Variable<T extends Object> extends Expression<T> {
                     ^
lib/core/data/journal_repository.dart:846:9: Error: A value of type 'Variable<String?>' can't be assigned to a variable of type 'Variable<Object>'.
 - 'Variable' is from 'package:drift/src/runtime/query_builder/query_builder.dart' ('/C:/Users/shufl/AppData/Local/Pub/Cache/hosted/pub.dev/drift-2.36.0/lib/src/runtime/query_builder/query_builder.dart').
 - 'Object' is from 'dart:core'.
        Variable<String?>(action),
        ^
Target kernel_snapshot_program failed: Exception


FAILURE: Build failed with an exception.

* What went wrong:
Execution failed for task ':app:compileFlutterBuildRelease' (registered by plugin 'com.android.internal.application').
> Process 'command 'C:\flutter\bin\flutter.bat'' finished with non-zero exit value 1

* Try:
> Run with --stacktrace option to get the stack trace.
> Run with --info or --debug option to get more log output.
> Run with --scan to get full insights from a Build Scan (powered by Develocity).
> Get more help at https://help.gradle.org.

BUILD FAILED in 4m 20s
Gradle task assembleRelease failed with exit code 1
```

