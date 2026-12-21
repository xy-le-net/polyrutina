# build_win.md

## 2026-12-21 11:54 — 0.1.3+14 —  • failed (1)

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

### flutter build windows --release
```
Building Windows application...                                 
Building Windows application...                                   195,1s
Target build_hooks failed : error : Building native assets failed. See the logs for more details. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
C:\Program Files\Microsoft Visual Studio\18\Community\MSBuild\Microsoft\VC\v180\Microsoft.CppCommon.targets(254,5): error MSB8066: Custom build for 'D:\polyrutina\build\windows\x64\CMakeFiles\a2532d35530a25d593179d5a1dd7b393\flutter_windows.dll.rule;D:\polyrutina\build\windows\x64\CMakeFiles\ea1607e43a830ab551947919613013f4\flutter_assemble.rule;D:\polyrutina\windows\flutter\CMakeLists.txt' exited with code 1. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
Build process failed.
```

## 2026-12-21 08:50 — 0.1.3+13 —  • success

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

### flutter build windows --release
```
Building Windows application...                                   359,4s
в€љ Built build\windows\x64\runner\Release\polyrutina.exe
```

## 2026-12-21 00:20 — 0.1.3+1 —  • success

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

### flutter build windows --release
```
Building Windows application...                                   358,7s
в€љ Built build\windows\x64\runner\Release\polyrutina.exe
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

### flutter build windows --release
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

### flutter build windows --release
```
 • (skipped: prep step failed)
```

## 2026-12-19 21:08 — 0.1.3+10 —  • success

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

### flutter build windows --release
```
Building Windows application...                                   493,3s
в€љ Built build\windows\x64\runner\Release\polyrutina.exe
```

## 2026-12-19 19:00 — 0.1.3+10 —  • success

### flutter clean
```
Deleting build...                                                  10,4s
Deleting .dart_tool...                                              56ms
Deleting ephemeral...                                                4ms
Deleting Generated.xcconfig...                                       0ms
Deleting flutter_export_environment.sh...                            0ms
Deleting ephemeral...                                                5ms
Deleting ephemeral...                                                5ms
Deleting ephemeral...                                                5ms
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
No issues found! (ran in 12.1s)
```

### flutter build windows --release
```
Building Windows application...                                  1064,8s
в€љ Built build\windows\x64\runner\Release\polyrutina.exe
```

## 2026-12-19 16:19 — 0.1.3+10 —  • failed (1)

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

### flutter build windows --release
```
Building Windows application...                                 
Building Windows application...                                   639,9s
MSBuild version 18.13.1-1.26561.2+ed0dd0e9b for .NET Framework

  1>Checking Build System
  1>Creating directories for 'sqlite3-populate'
  Performing download step (download, verify and extract) for 'sqlite3-populate'
  -- Downloading...
     dst='D:/polyrutina/build/windows/x64/_deps/sqlite3-subbuild/sqlite3-populate-prefix/src/sqlite-autoconf-3520000.tar.gz'
     timeout='none'
     inactivity timeout='none'
  -- Using src='https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz'
  -- Retrying...
  -- Using src='https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz'
  -- Retry after 5 seconds (attempt #2) ...
  -- Using src='https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz'
  -- Retry after 5 seconds (attempt #3) ...
  -- Using src='https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz'
  -- Retry after 15 seconds (attempt #4) ...
  -- Using src='https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz'
  -- Retry after 60 seconds (attempt #5) ...
  -- Using src='https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz'
  CMake Error at sqlite3-subbuild/sqlite3-populate-prefix/src/sqlite3-populate-stamp/download-sqlite3-populate.cmake:163 (message):
    Each download failed!

CUSTOMBUILD : error : downloading 'https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz' failed [D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\sqlite3-populate.vcxproj]
            status_code: 35
            status_string: "SSL connect error.  If this is due to https certificate verification failure, one may set environment variable CMAKE_TLS_VERIFY=0 to suppress it."
            log:
            --- LOG BEGIN ---
            timeout on name lookup is not supported

    Host sqlite.org:443 was resolved.

    IPv6: (none)

    IPv4: 194.195.208.62

      Trying 194.195.208.62:443...

    schannel: disabled automatic use of client certificate

    ALPN: curl offers h2,http/1.1

    Recv failure: Connection was reset

    schannel: failed to receive handshake, SSL/TLS connection failed

    closing connection #0



            --- LOG END ---
CUSTOMBUILD : error : downloading 'https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz' failed [D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\sqlite3-populate.vcxproj]
            status_code: 35
            status_string: "SSL connect error.  If this is due to https certificate verification failure, one may set environment variable CMAKE_TLS_VERIFY=0 to suppress it."
            log:
            --- LOG BEGIN ---
            timeout on name lookup is not supported

    Host sqlite.org:443 was resolved.

    IPv6: (none)

    IPv4: 194.195.208.62

      Trying 194.195.208.62:443...

    schannel: disabled automatic use of client certificate

    ALPN: curl offers h2,http/1.1

    Recv failure: Connection was reset

    schannel: failed to receive handshake, SSL/TLS connection failed

    closing connection #0



            --- LOG END ---
CUSTOMBUILD : error : downloading 'https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz' failed [D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\sqlite3-populate.vcxproj]
            status_code: 35
            status_string: "SSL connect error.  If this is due to https certificate verification failure, one may set environment variable CMAKE_TLS_VERIFY=0 to suppress it."
            log:
            --- LOG BEGIN ---
            timeout on name lookup is not supported

    Host sqlite.org:443 was resolved.

    IPv6: (none)

    IPv4: 194.195.208.62

      Trying 194.195.208.62:443...

    schannel: disabled automatic use of client certificate

    ALPN: curl offers h2,http/1.1

    Recv failure: Connection was reset

    schannel: failed to receive handshake, SSL/TLS connection failed

    closing connection #0



            --- LOG END ---
CUSTOMBUILD : error : downloading 'https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz' failed [D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\sqlite3-populate.vcxproj]
            status_code: 35
            status_string: "SSL connect error.  If this is due to https certificate verification failure, one may set environment variable CMAKE_TLS_VERIFY=0 to suppress it."
            log:
            --- LOG BEGIN ---
            timeout on name lookup is not supported

    Host sqlite.org:443 was resolved.

    IPv6: (none)

    IPv4: 194.195.208.62

      Trying 194.195.208.62:443...

    schannel: disabled automatic use of client certificate

    ALPN: curl offers h2,http/1.1

    Recv failure: Connection was reset

    schannel: failed to receive handshake, SSL/TLS connection failed

    closing connection #0



            --- LOG END ---
CUSTOMBUILD : error : downloading 'https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz' failed [D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\sqlite3-populate.vcxproj]
            status_code: 35
            status_string: "SSL connect error.  If this is due to https certificate verification failure, one may set environment variable CMAKE_TLS_VERIFY=0 to suppress it."
            log:
            --- LOG BEGIN ---
            timeout on name lookup is not supported

    Host sqlite.org:443 was resolved.

    IPv6: (none)

    IPv4: 194.195.208.62

      Trying 194.195.208.62:443...

    schannel: disabled automatic use of client certificate

    ALPN: curl offers h2,http/1.1

    Recv failure: Connection was reset

    schannel: failed to receive handshake, SSL/TLS connection failed

    closing connection #0



            --- LOG END ---
CUSTOMBUILD : error : downloading 'https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz' failed [D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\sqlite3-populate.vcxproj]
            status_code: 35
            status_string: "SSL connect error.  If this is due to https certificate verification failure, one may set environment variable CMAKE_TLS_VERIFY=0 to suppress it."
            log:
            --- LOG BEGIN ---
            timeout on name lookup is not supported

    Host sqlite.org:443 was resolved.

    IPv6: (none)

    IPv4: 194.195.208.62

      Trying 194.195.208.62:443...

    schannel: disabled automatic use of client certificate

    ALPN: curl offers h2,http/1.1

    Recv failure: Connection was reset

    schannel: failed to receive handshake, SSL/TLS connection failed

    closing connection #0



            --- LOG END ---




C:\Program Files\Microsoft Visual Studio\18\Community\MSBuild\Microsoft\VC\v180\Microsoft.CppCommon.targets(254,5): error MSB8066: Custom build for 'D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\CMakeFiles\075a57d3a39c8a968aa914ff04e97ed0\sqlite3-populate-download.rule;D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\CMakeFiles\075a57d3a39c8a968aa914ff04e97ed0\sqlite3-populate-update.rule;D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\CMakeFiles\075a57d3a39c8a968aa914ff04e97ed0\sqlite3-populate-patch.rule;D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\CMakeFiles\075a57d3a39c8a968aa914ff04e97ed0\sqlite3-populate-configure.rule;D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\CMakeFiles\075a57d3a39c8a968aa914ff04e97ed0\sqlite3-populate-build.rule;D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\CMakeFiles\075a57d3a39c8a968aa914ff04e97ed0\sqlite3-populate-install.rule;D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\CMakeFiles\075a57d3a39c8a968aa914ff04e97ed0\sqlite3-populate-test.rule;D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\CMakeFiles\793de33c1e9cab56502491227720e952\sqlite3-populate-complete.rule;D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\CMakeFiles\8a97fddc963dbf86c8a351b9f3b3ccba\sqlite3-populate.rule;D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\CMakeLists.txt' exited with code 1. [D:\polyrutina\build\windows\x64\_deps\sqlite3-subbuild\sqlite3-populate.vcxproj]

CMake Error at C:/Program Files/Microsoft Visual Studio/18/Community/Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/share/cmake-4.3/Modules/FetchContent.cmake:1931 (message):
  Build step for sqlite3 failed: 1
Call Stack (most recent call first):
  C:/Program Files/Microsoft Visual Studio/18/Community/Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/share/cmake-4.3/Modules/FetchContent.cmake:1622 (__FetchContent_populateSubbuild)
  C:/Program Files/Microsoft Visual Studio/18/Community/Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/share/cmake-4.3/Modules/FetchContent.cmake:2158:EVAL:2 (__FetchContent_doPopulation)
  C:/Program Files/Microsoft Visual Studio/18/Community/Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/share/cmake-4.3/Modules/FetchContent.cmake:2158 (cmake_language)
  C:/Program Files/Microsoft Visual Studio/18/Community/Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/share/cmake-4.3/Modules/FetchContent.cmake:2399 (__FetchContent_Populate)
  flutter/ephemeral/.plugin_symlinks/sqlite3_flutter_libs/windows/CMakeLists.txt:41 (FetchContent_MakeAvailable)


Unable to generate build files
```

## 2026-12-18 22:25 — 0.1.3+8 —  • success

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

### flutter build windows --release
```
Building Windows application...                                   451,8s
в€љ Built build\windows\x64\runner\Release\polyrutina.exe
```

## 2026-12-18 08:11 — 0.1.3+7 —  • failed (1)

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

### flutter build windows --release
```
Building Windows application...                                 
Building Windows application...                                   203,6s
lib/features/routines/presentation/routine_flags.dart(19,1): error GEE892CD5: The '===' operator is not supported. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(19,4): error GEE892CD5: The '===' operator is not supported. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(30,1): error GEE892CD5: The '===' operator is not supported. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(30,4): error GEE892CD5: The '===' operator is not supported. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(18,1): error G25387D61: Expected an identifier, but got '<<'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(18,3): error G25387D61: Expected an identifier, but got '<<'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(18,5): error G25387D61: Expected an identifier, but got '<<'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(18,9): error G67247B7E: Expected '>' after this. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(19,1): error G67247B7E: Expected '[' before this. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(19,4): error G25387D61: Expected an identifier, but got '==='. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(21,1): error G25387D61: Expected an identifier, but got '>>>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(21,4): error G25387D61: Expected an identifier, but got '>>>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(21,7): error G25387D61: Expected an identifier, but got '>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(28,1): error G25387D61: Expected an identifier, but got '<<'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(28,3): error G25387D61: Expected an identifier, but got '<<'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(28,5): error G25387D61: Expected an identifier, but got '<<'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(28,9): error G67247B7E: Expected '>' after this. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(29,3): error G67247B7E: Expected '[' before this. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(29,3): error G67247B7E: Expected ',' before this. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(30,1): error G25387D61: Expected an identifier, but got '==='. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(30,7): error G25387D61: Expected an identifier, but got '='. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(33,1): error G25387D61: Expected an identifier, but got '>>>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(33,4): error G25387D61: Expected an identifier, but got '>>>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(33,7): error G25387D61: Expected an identifier, but got '>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/database.g.dart(1450,45): error G5FE39F1E: Type 'JournalProjectionHealth' not found. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/database.g.dart(1450,7): error G76B49859: The non-abstract class '$JournalProjectionHealthTable' is missing implementations for these members: [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/database.g.dart(1450,7): error G7A441EB1: 'Object' doesn't implement 'Table' so it can't be used with 'TableInfo<$JournalProjectionHealthTable, JournalProjectionHealthData>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(18,9): error G58B75580: 'HEAD' isn't a type. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(19,1): error GA1416F4E: The string '===' isn't a user-definable operator. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(19,7): error G67247B7E: Expected ',' before this. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(21,9): error GC9768DF9: Undefined name 'UI_wrx'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(19,7): error G4020727C: Not a constant expression. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(28,9): error G58B75580: 'HEAD' isn't a type. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(30,4): error G67247B7E: Expected ',' before this. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(30,4): error GA1416F4E: The string '===' isn't a user-definable operator. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/features/routines/presentation/routine_flags.dart(33,9): error GC9768DF9: Undefined name 'UI_wrx'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(488,9): error G4699A223: Type argument 'int?' doesn't conform to the bound 'Object' of the type variable 'T' on 'Variable'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(488,9): error G44692867: A value of type 'Variable<int?>' can't be assigned to a variable of type 'Variable<Object>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(522,55): error GC2F972A8: The argument type 'QueryRow' can't be assigned to the parameter type 'TypedResult'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(549,36): error GC2F972A8: The argument type 'String' can't be assigned to the parameter type 'Expression<String?>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(549,22): error G4699A223: Type argument 'String?' doesn't conform to the bound 'Object' of the type variable 'D' on 'TypedResult.read'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(552,27): error GC2F972A8: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(554,28): error GC2F972A8: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(555,34): error GC2F972A8: The argument type 'String' can't be assigned to the parameter type 'Expression<int?>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(555,23): error G4699A223: Type argument 'int?' doesn't conform to the bound 'Object' of the type variable 'D' on 'TypedResult.read'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(556,29): error GC2F972A8: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(557,30): error GC2F972A8: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(558,29): error GC2F972A8: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(552,17): error GC2F972A8: The argument type 'int?' can't be assigned to the parameter type 'int'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(554,18): error GC2F972A8: The argument type 'int?' can't be assigned to the parameter type 'int'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(556,19): error GC2F972A8: The argument type 'int?' can't be assigned to the parameter type 'int'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(557,20): error GC2F972A8: The argument type 'int?' can't be assigned to the parameter type 'int'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(558,19): error GC2F972A8: The argument type 'int?' can't be assigned to the parameter type 'int'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(563,37): error GC2F972A8: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(565,31): error GC2F972A8: The argument type 'int?' can't be assigned to the parameter type 'int'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(571,28): error GC2F972A8: The argument type 'String' can't be assigned to the parameter type 'Expression<int>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(569,13): error GC2F972A8: The argument type 'int?' can't be assigned to the parameter type 'int'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(571,18): error GC2F972A8: The argument type 'int?' can't be assigned to the parameter type 'int'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(846,9): error G4699A223: Type argument 'String?' doesn't conform to the bound 'Object' of the type variable 'T' on 'Variable'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
lib/core/data/journal_repository.dart(846,9): error G44692867: A value of type 'Variable<String?>' can't be assigned to a variable of type 'Variable<Object>'. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
C:\Program Files\Microsoft Visual Studio\18\Community\MSBuild\Microsoft\VC\v180\Microsoft.CppCommon.targets(254,5): error MSB8066: Custom build for 'D:\polyrutina\build\windows\x64\CMakeFiles\a2532d35530a25d593179d5a1dd7b393\flutter_windows.dll.rule;D:\polyrutina\build\windows\x64\CMakeFiles\ea1607e43a830ab551947919613013f4\flutter_assemble.rule' exited with code 1. [D:\polyrutina\build\windows\x64\flutter\flutter_assemble.vcxproj]
Build process failed.
```

