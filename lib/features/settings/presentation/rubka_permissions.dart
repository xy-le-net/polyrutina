// Shows platform permission state and links to permission settings.

import 'dart:async';

import 'package:polyrutina/core/localization/providers.dart';
import 'package:polyrutina/features/settings/application/operational_layer.dart';
import 'package:polyrutina/features/settings/application/providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:polyrutina/shared/presentation/bort_metrics.dart';
import 'package:polyrutina/shared/presentation/pults/pult_core.dart';
import 'package:polyrutina/shared/presentation/sheen.dart';
import 'package:polyrutina/shared/presentation/widgets/block.dart';
import 'package:polyrutina/features/settings/presentation/rubka_columns.dart';

class _PermEntry {
  final String key;
  final Permission permission;
  final String windowsSettingsUri;
  // Name of the operational-layer flag governing this permission.
  final String toggleKey;
  const _PermEntry({
    required this.key,
    required this.permission,
    required this.windowsSettingsUri,
    required this.toggleKey,
  });
}

class RubkaPermissions extends ConsumerStatefulWidget {
  final int parity;

  const RubkaPermissions({super.key, this.parity = 4});

  @override
  ConsumerState<RubkaPermissions> createState() => _RubkaPermissionsState();
}

class _RubkaPermissionsState extends ConsumerState<RubkaPermissions>
    with WidgetsBindingObserver {
  static const List<_PermEntry> _entries = [
    _PermEntry(
      key: 'perm.notifications',
      permission: Permission.notification,
      windowsSettingsUri: 'ms-settings:notifications',
      toggleKey: 'notifications_enabled',
    ),
    _PermEntry(
      key: 'perm.location',
      permission: Permission.locationWhenInUse,
      windowsSettingsUri: 'ms-settings:privacy-location',
      toggleKey: 'geolocation_enabled',
    ),
    _PermEntry(
      key: 'perm.camera',
      permission: Permission.camera,
      windowsSettingsUri: 'ms-settings:privacy-webcam',
      toggleKey: 'camera_enabled',
    ),
    _PermEntry(
      key: 'perm.microphone',
      permission: Permission.microphone,
      windowsSettingsUri: 'ms-settings:privacy-microphone',
      toggleKey: 'microphone_enabled',
    ),
  ];

  final Map<Permission, PermissionStatus> _statuses = {};
  bool _loading = true;
  ProviderSubscription<OperationalLayer>? _blockSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Re-check OS permission statuses whenever the block is expanded.
    _blockSub = ref.listenManual<OperationalLayer>(
      operationalLayerProvider,
      (prev, next) {
        if (prev?.blockPermissions != next.blockPermissions &&
            next.blockPermissions) {
          unawaited(_refreshAll());
        }
      },
    );
    _refreshAll();
  }

  @override
  void dispose() {
    _blockSub?.close();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshAll();
  }

  Future<void> _refreshAll() async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    for (final e in _entries) {
      try {
        _statuses[e.permission] = await e.permission.status;
      } catch (error, stackTrace) {
        debugPrint(
          'Permission status check failed for ${e.key}: $error\n$stackTrace',
        );
        _statuses[e.permission] = PermissionStatus.denied;
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  // Opens the OS permission settings for one entry (Windows: the
  // corresponding ms-settings URI; elsewhere: the app settings page).
  Future<void> _openSystemSettings(_PermEntry e) async {
    final i18n = ref.read(i18nProvider)!;
    if (defaultTargetPlatform == TargetPlatform.windows) {
      try {
        final opened = await launchUrl(
          Uri.parse(e.windowsSettingsUri),
          mode: LaunchMode.externalApplication,
        );
        if (!opened && mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(
                i18n.t('perm.settings_failed'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          );
        }
      } catch (error, stackTrace) {
        debugPrint(
          'Opening Windows settings failed for ${e.key}: $error\n$stackTrace',
        );
        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(
                i18n.t('perm.settings_failed'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          );
        }
      }
      return;
    }

    try {
      final opened = await openAppSettings();
      if (!opened && mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              i18n.t('perm.settings_failed'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
    } catch (error, stackTrace) {
      debugPrint(
        'Opening app settings failed for ${e.key}: $error\n$stackTrace',
      );
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              i18n.t('perm.settings_failed'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
    }
  }

  // Tap: toggles the app-level flag. When enabling and the OS permission
  // is not granted, requests it (or opens the system settings after a
  // hard denial); when disabling, only the flag flips — the OS permission
  // is not revoked.
  Future<void> _onTap(_PermEntry e) async {
    final bort = ref.read(operationalLayerProvider);
    final enabled = bort.allAsStrings[e.toggleKey] == 'true';
    if (enabled) {
      bort.setBool(e.toggleKey, false);
      return;
    }
    bort.setBool(e.toggleKey, true);

    // Enabling: if the OS permission is not granted, request it (or
    // open the settings page after a hard denial). On Windows there is
    // no OS permission check; the flag alone governs.
    if (defaultTargetPlatform == TargetPlatform.windows) return;
    PermissionStatus status;
    try {
      status = await e.permission.status;
    } catch (error, stackTrace) {
      debugPrint(
        'Permission status check failed for ${e.key}: $error\n$stackTrace',
      );
      status = PermissionStatus.denied;
    }
    if (status == PermissionStatus.granted) return;
    if (status == PermissionStatus.permanentlyDenied ||
        status == PermissionStatus.restricted) {
      await _openSystemSettings(e);
      return;
    }
    try {
      await e.permission.request();
    } catch (error, stackTrace) {
      debugPrint('Permission request failed for ${e.key}: $error\n$stackTrace');
    }
    if (!mounted) return;
    await _refreshAll();
  }

  @override
  Widget build(BuildContext context) {
    final bort = ref.watch(operationalLayerProvider);
    final i18n = ref.watch(i18nProvider)!;
    final fg = bort.fg;
    final mid = bort.mid;
    final bg = bort.bg;
    final fgsignal = bort.fgsignal;
    final side = PultScope.of(context).smallSide;
    final metrics = BortMetrics.of(context, compact: true);
    final isWindows = defaultTargetPlatform == TargetPlatform.windows;
    final sheenTarget = nearestSignal(bort.bg, bort.fgsignal, bort.bgsignal);

    final rows = <Widget>[];
    for (final e in _entries) {
      final flagOn = bort.allAsStrings[e.toggleKey] == 'true';
      final s = _statuses[e.permission] ?? PermissionStatus.denied;
      final granted = isWindows || s == PermissionStatus.granted;
      final on = flagOn && granted;
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: RubkaColumns(
            key: ValueKey('perm_row_${e.key}'),
            side: side,
            rightHanded: bort.rightHanded,
            content: Text(
              i18n.t(e.key),
              textAlign: TextAlign.end,
              style: TextStyle(color: fg),
            ),
            controls: Tooltip(
              message: isWindows ? i18n.t('perm.open_settings') : '',
              child: Pult(
                spec: PultSpec(
                  id: 'perm_${e.key}',
                  icon: on ? Icons.check_box : Icons.check_box_outline_blank,
                  selected: on,
                  disabled: _loading,
                  onTap: _loading ? null : () => _onTap(e),
                  onLongPress: _loading ? null : () => _openSystemSettings(e),
                ),
                fg: fg,
                bg: bg,
                signal: fgsignal,
                overrideSize: side,
              ),
            ),
          ),
        ),
      );
    }

    return Block(
      title: i18n.t('bort.permissions'),
      collapsed: !bort.blockPermissions,
      onToggleCollapsed: () =>
          bort.setBool('block_permissions', !bort.blockPermissions),
      bg: bg,
      dim: mid,
      fg: fg,
      signal: fgsignal,
      titleColor: fgsignal,
      titleSize: metrics.textSize(
        bort.blockPermissions ? BortTextRole.caption : BortTextRole.header,
      ),
      expandMarkSize: metrics.textSize(BortTextRole.caption),
      pad: side * bort.kFramePad,
      gap: side * bort.kBlockGap,
      strokeW: side * bort.kStroke,
      radiusW: side * bort.kRadius,
      parity: widget.parity,
      sheen: true,
      sheenTarget: sheenTarget,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: rows,
      ),
    );
  }
}