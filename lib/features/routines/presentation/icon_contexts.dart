// Catalogue of icon contexts: every place where an icon is drawn, with
// the current icon and the proposed alternatives. Shown in Rubka's
// technical panel so the icon for each place can be picked.

import 'package:material_ui/material_ui.dart';

/// One candidate for an icon context: a text sign (rendered as a
/// character; U+FE0E keeps the monochrome form where an emoji
/// presentation exists) or a Material icon.
class IconCandidate {
  final String label;
  final String? sign;
  final IconData? icon;

  const IconCandidate.sign(this.label, this.sign) : icon = null;
  const IconCandidate.icon(this.label, this.icon) : sign = null;
}

/// Current mark and candidates for one place.
class IconContext {
  final String section;
  final String name;
  final int? bit;
  final String? currentSign;
  final IconData? currentIcon;
  final List<IconCandidate> signs;
  final List<IconCandidate> icons;

  const IconContext({
    required this.section,
    required this.name,
    this.bit,
    this.currentSign,
    this.currentIcon,
    this.signs = const [],
    required this.icons,
  });
}

const List<IconContext> kIconContexts = [
  // ── flags (journal bits, ordered by bit position) ─────────────────
  IconContext(
    section: 'flags',
    name: 'urgent',
    bit: 1 << 0,
    currentIcon: Icons.flag,
    icons: [
      IconCandidate.icon('flag', Icons.flag),
      IconCandidate.icon('priority_high', Icons.priority_high),
      IconCandidate.icon('error_outline', Icons.error_outline),
      IconCandidate.icon('access_time', Icons.access_time),
      IconCandidate.icon(
        'notification_important_outlined',
        Icons.notification_important_outlined,
      ),
      IconCandidate.icon(
        'report_problem_outlined',
        Icons.report_problem_outlined,
      ),
    ],
  ),
  IconContext(
    section: 'flags',
    name: 'emergency',
    bit: 1 << 1,
    currentIcon: Icons.local_fire_department,
    icons: [
      IconCandidate.icon('local_fire_department', Icons.local_fire_department),
      IconCandidate.icon(
        'local_fire_department_outlined',
        Icons.local_fire_department_outlined,
      ),
      IconCandidate.icon('warning_amber', Icons.warning_amber),
      IconCandidate.icon('dangerous_outlined', Icons.dangerous_outlined),
      IconCandidate.icon('emergency_outlined', Icons.emergency_outlined),
      IconCandidate.icon('report_outlined', Icons.report_outlined),
      IconCandidate.icon('crisis_alert_outlined', Icons.crisis_alert_outlined),
    ],
  ),
  IconContext(
    section: 'flags',
    name: 'important',
    bit: 1 << 2,
    currentIcon: Icons.star,
    icons: [
      IconCandidate.icon('star', Icons.star),
      IconCandidate.icon('star_border', Icons.star_border),
      IconCandidate.icon('push_pin_outlined', Icons.push_pin_outlined),
      IconCandidate.icon('bookmark_outline', Icons.bookmark_outline),
      IconCandidate.icon('flag_outlined', Icons.flag_outlined),
      IconCandidate.icon('grade', Icons.grade),
    ],
  ),
  IconContext(
    section: 'flags',
    name: 'busted',
    bit: 1 << 3,
    currentIcon: Icons.construction,
    signs: [
      IconCandidate.sign('hammer_and_pick', '⚒︎'),
      IconCandidate.sign('heavy_greek_cross', '✚'),
      IconCandidate.sign('reference_mark', '※'),
      IconCandidate.sign('open_cross', '✜'),
      IconCandidate.sign('dagger', '†'),
      IconCandidate.sign('maltese_cross', '✠'),
    ],
    icons: [
      IconCandidate.icon('construction', Icons.construction),
      IconCandidate.icon('build_outlined', Icons.build_outlined),
      IconCandidate.icon('handyman_outlined', Icons.handyman_outlined),
      IconCandidate.icon(
        'home_repair_service_outlined',
        Icons.home_repair_service_outlined,
      ),
      IconCandidate.icon('architecture', Icons.architecture),
      IconCandidate.icon('hardware_outlined', Icons.hardware_outlined),
    ],
  ),
  IconContext(
    section: 'flags',
    name: 'complex',
    bit: 1 << 4,
    currentIcon: Icons.fitness_center,
    icons: [
      IconCandidate.icon('fitness_center', Icons.fitness_center),
      IconCandidate.icon('all_inclusive', Icons.all_inclusive),
      IconCandidate.icon('hub_outlined', Icons.hub_outlined),
      IconCandidate.icon('account_tree_outlined', Icons.account_tree_outlined),
      IconCandidate.icon('insights_outlined', Icons.insights_outlined),
      IconCandidate.icon('polyline', Icons.polyline),
    ],
  ),
  IconContext(
    section: 'flags',
    name: 'disputable',
    bit: 1 << 5,
    currentIcon: Icons.help_outlined,
    signs: [
      IconCandidate.sign('warning_sign', '⚠︎'),
      IconCandidate.sign('triangle_up', '△'),
      IconCandidate.sign('circled_division_slash', '⊘'),
    ],
    icons: [
      IconCandidate.icon('help_outlined', Icons.help_outlined),
      IconCandidate.icon('warning_amber', Icons.warning_amber),
      IconCandidate.icon(
        'report_problem_outlined',
        Icons.report_problem_outlined,
      ),
      IconCandidate.icon('error_outline', Icons.error_outline),
      IconCandidate.icon('rule_outlined', Icons.rule_outlined),
    ],
  ),
  IconContext(
    section: 'flags',
    name: 'anchored',
    bit: 1 << 6,
    currentIcon: Icons.verified_user,
    icons: [
      IconCandidate.icon('verified_user', Icons.verified_user),
      IconCandidate.icon('anchor', Icons.anchor),
      IconCandidate.icon('verified_outlined', Icons.verified_outlined),
      IconCandidate.icon('check_circle_outline', Icons.check_circle_outline),
      IconCandidate.icon('lock_outline', Icons.lock_outline),
      IconCandidate.icon('done_all', Icons.done_all),
    ],
  ),
  IconContext(
    section: 'flags',
    name: 'correction',
    bit: 1 << 7,
    currentIcon: Icons.edit_note,
    signs: [
      IconCandidate.sign('pilcrow', '¶'),
      IconCandidate.sign('dagger', '†'),
      IconCandidate.sign('increment', 'Δ'),
    ],
    icons: [
      IconCandidate.icon('edit_note', Icons.edit_note),
      IconCandidate.icon('edit_outlined', Icons.edit_outlined),
      IconCandidate.icon(
        'drive_file_rename_outline',
        Icons.drive_file_rename_outline,
      ),
      IconCandidate.icon('history_edu_outlined', Icons.history_edu_outlined),
      IconCandidate.icon('draw_outlined', Icons.draw_outlined),
    ],
  ),
  IconContext(
    section: 'flags',
    name: 'nightscribe',
    bit: 1 << 8,
    currentIcon: Icons.architecture,
    icons: [
      IconCandidate.icon('architecture', Icons.architecture),
      IconCandidate.icon('nightlight_outlined', Icons.nightlight_outlined),
      IconCandidate.icon('dark_mode_outlined', Icons.dark_mode_outlined),
      IconCandidate.icon('bedtime_outlined', Icons.bedtime_outlined),
      IconCandidate.icon('history', Icons.history),
      IconCandidate.icon('schedule', Icons.schedule),
    ],
  ),

  // ── root pult ─────────────────────────────────────────────────────
  IconContext(
    section: 'root',
    name: 'root_pult',
    currentIcon: Icons.dashboard,
    icons: [
      IconCandidate.icon('dashboard', Icons.dashboard),
      IconCandidate.icon('apps', Icons.apps),
      IconCandidate.icon('apps_outlined', Icons.apps_outlined),
      IconCandidate.icon('widgets_outlined', Icons.widgets_outlined),
      IconCandidate.icon('grid_view', Icons.grid_view),
      IconCandidate.icon('view_module_outlined', Icons.view_module_outlined),
      IconCandidate.icon('menu', Icons.menu),
    ],
  ),

  // ── Rubka ─────────────────────────────────────────────────────────
  IconContext(
    section: 'rubka',
    name: 'rubka_tab',
    currentIcon: Icons.settings,
    icons: [
      IconCandidate.icon('settings', Icons.settings),
      IconCandidate.icon('settings_outlined', Icons.settings_outlined),
      IconCandidate.icon('dashboard', Icons.dashboard),
      IconCandidate.icon('tune', Icons.tune),
      IconCandidate.icon('room_preferences', Icons.room_preferences),
      IconCandidate.icon('dashboard_outlined', Icons.dashboard_outlined),
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'compress',
    currentIcon: Icons.compress,
    icons: [
      IconCandidate.icon('compress', Icons.compress),
      IconCandidate.icon('folder_zip_outlined', Icons.folder_zip_outlined),
      IconCandidate.icon('archive_outlined', Icons.archive_outlined),
      IconCandidate.icon('folder_zip', Icons.folder_zip),
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'dlo',
    currentIcon: Icons.bug_report_outlined,
    icons: [
      IconCandidate.icon('bug_report_outlined', Icons.bug_report_outlined),
      IconCandidate.icon(
        'warning_amber_outlined',
        Icons.warning_amber_outlined,
      ),
      IconCandidate.icon('troubleshoot', Icons.troubleshoot),
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'dlo_projection',
    currentIcon: Icons.broken_image,
    icons: [
      IconCandidate.icon('broken_image', Icons.broken_image),
      IconCandidate.icon('broken_image_outlined', Icons.broken_image_outlined),
      IconCandidate.icon('healing_outlined', Icons.healing_outlined),
      IconCandidate.icon('build_outlined', Icons.build_outlined),
      IconCandidate.icon(
        'report_problem_outlined',
        Icons.report_problem_outlined,
      ),
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'dlo_noop',
    currentIcon: Icons.insert_drive_file_outlined,
    icons: [
      IconCandidate.icon(
        'insert_drive_file_outlined',
        Icons.insert_drive_file_outlined,
      ),
      IconCandidate.icon('help_outline', Icons.help_outline),
      IconCandidate.icon('question_mark', Icons.question_mark),
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'dlo_conflicts',
    currentIcon: Icons.call_split,
    icons: [
      IconCandidate.icon('call_split', Icons.call_split),
      IconCandidate.icon('compare_arrows', Icons.compare_arrows),
      IconCandidate.icon('merge_type', Icons.merge_type),
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'dlo_export',
    currentIcon: Icons.upload,
    icons: [
      IconCandidate.icon('upload', Icons.upload),
      IconCandidate.icon('archive_outlined', Icons.archive_outlined),
      IconCandidate.icon('bug_report_outlined', Icons.bug_report_outlined),
      IconCandidate.icon('save_alt', Icons.save_alt),
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'export',
    currentIcon: Icons.upload,
    icons: [
      IconCandidate.icon('upload', Icons.upload),
      IconCandidate.icon('upload_file', Icons.upload_file),
      IconCandidate.icon('archive_outlined', Icons.archive_outlined),
      IconCandidate.icon('outbox_outlined', Icons.outbox_outlined),
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'import',
    currentIcon: Icons.download,
    icons: [
      IconCandidate.icon('download', Icons.download),
      IconCandidate.icon(
        'file_download_outlined',
        Icons.file_download_outlined,
      ),
      IconCandidate.icon(
        'download_for_offline_outlined',
        Icons.download_for_offline_outlined,
      ),
      IconCandidate.icon('unarchive_outlined', Icons.unarchive_outlined),
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'vibration',
    currentIcon: Icons.vibration,
    icons: [
      IconCandidate.icon('vibration', Icons.vibration),
      IconCandidate.icon('vibration_outlined', Icons.vibration_outlined),
      IconCandidate.icon('waves', Icons.waves),
      IconCandidate.icon('smartphone_outlined', Icons.smartphone_outlined),
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'color',
    currentIcon: Icons.color_lens_outlined,
    icons: [
      IconCandidate.icon('color_lens_outlined', Icons.color_lens_outlined),
      IconCandidate.icon('palette_outlined', Icons.palette_outlined),
    ],
  ),

  // ── routine list ──────────────────────────────────────────────────
  IconContext(
    section: 'list',
    name: 'root_field',
    currentIcon: Icons.layers,
    icons: [
      IconCandidate.icon('layers', Icons.layers),
      IconCandidate.icon('layers_outlined', Icons.layers_outlined),
      IconCandidate.icon('account_tree_outlined', Icons.account_tree_outlined),
      IconCandidate.icon('hub_outlined', Icons.hub_outlined),
      IconCandidate.icon('folder_outlined', Icons.folder_outlined),
    ],
  ),
  IconContext(
    section: 'list',
    name: 'field_traces',
    currentIcon: Icons.text_snippet,
    icons: [
      IconCandidate.icon('text_snippet', Icons.text_snippet),
      IconCandidate.icon('notes_outlined', Icons.notes_outlined),
      IconCandidate.icon('description_outlined', Icons.description_outlined),
      IconCandidate.icon(
        'sticky_note_2_outlined',
        Icons.sticky_note_2_outlined,
      ),
      IconCandidate.icon('article_outlined', Icons.article_outlined),
    ],
  ),
  IconContext(
    section: 'list',
    name: 'rename',
    currentIcon: Icons.edit,
    icons: [
      IconCandidate.icon('edit', Icons.edit),
      IconCandidate.icon('edit_outlined', Icons.edit_outlined),
      IconCandidate.icon(
        'drive_file_rename_outline',
        Icons.drive_file_rename_outline,
      ),
    ],
  ),
  IconContext(
    section: 'list',
    name: 'new_branch',
    currentIcon: Icons.subdirectory_arrow_right,
    icons: [
      IconCandidate.icon(
        'subdirectory_arrow_right',
        Icons.subdirectory_arrow_right,
      ),
      IconCandidate.icon('add_box_outlined', Icons.add_box_outlined),
      IconCandidate.icon(
        'create_new_folder_outlined',
        Icons.create_new_folder_outlined,
      ),
      IconCandidate.icon('add_circle_outline', Icons.add_circle_outline),
    ],
  ),
  IconContext(
    section: 'list',
    name: 'shake',
    currentIcon: Icons.cleaning_services,
    icons: [
      IconCandidate.icon('cleaning_services', Icons.cleaning_services),
      IconCandidate.icon(
        'cleaning_services_outlined',
        Icons.cleaning_services_outlined,
      ),
      IconCandidate.icon('alt_route', Icons.alt_route),
      IconCandidate.icon('auto_delete_outlined', Icons.auto_delete_outlined),
      IconCandidate.icon('delete_sweep_outlined', Icons.delete_sweep_outlined),
    ],
  ),
  IconContext(
    section: 'list',
    name: 'text_trace',
    currentIcon: Icons.edit_note,
    icons: [
      IconCandidate.icon('edit_note', Icons.edit_note),
      IconCandidate.icon('notes', Icons.notes),
      IconCandidate.icon(
        'sticky_note_2_outlined',
        Icons.sticky_note_2_outlined,
      ),
      IconCandidate.icon('subject', Icons.subject),
    ],
  ),

  // ── plate chips (media kinds) ─────────────────────────────────────
  IconContext(
    section: 'plate',
    name: 'media_audio',
    currentIcon: Icons.mic,
    icons: [
      IconCandidate.icon('mic', Icons.mic),
      IconCandidate.icon('mic_none', Icons.mic_none),
      IconCandidate.icon('graphic_eq', Icons.graphic_eq),
    ],
  ),
  IconContext(
    section: 'plate',
    name: 'media_photo',
    currentIcon: Icons.photo_camera,
    icons: [
      IconCandidate.icon('photo_camera', Icons.photo_camera),
      IconCandidate.icon('photo_camera_outlined', Icons.photo_camera_outlined),
      IconCandidate.icon('image_outlined', Icons.image_outlined),
    ],
  ),
  IconContext(
    section: 'plate',
    name: 'media_video',
    currentIcon: Icons.videocam,
    icons: [
      IconCandidate.icon('videocam', Icons.videocam),
      IconCandidate.icon('videocam_outlined', Icons.videocam_outlined),
      IconCandidate.icon('movie_outlined', Icons.movie_outlined),
    ],
  ),
  IconContext(
    section: 'plate',
    name: 'media_geo',
    currentIcon: Icons.place,
    icons: [
      IconCandidate.icon('place', Icons.place),
      IconCandidate.icon('place_outlined', Icons.place_outlined),
      IconCandidate.icon('location_on_outlined', Icons.location_on_outlined),
    ],
  ),
  IconContext(
    section: 'plate',
    name: 'media_file',
    currentIcon: Icons.attach_file,
    icons: [
      IconCandidate.icon('attach_file', Icons.attach_file),
      IconCandidate.icon('insert_drive_file', Icons.insert_drive_file),
      IconCandidate.icon('description_outlined', Icons.description_outlined),
    ],
  ),

  // ── routine block ─────────────────────────────────────────────────
  IconContext(
    section: 'block',
    name: 'date',
    currentIcon: Icons.event,
    icons: [
      IconCandidate.icon('event', Icons.event),
      IconCandidate.icon('event_outlined', Icons.event_outlined),
      IconCandidate.icon(
        'calendar_today_outlined',
        Icons.calendar_today_outlined,
      ),
      IconCandidate.icon('today_outlined', Icons.today_outlined),
    ],
  ),
  IconContext(
    section: 'block',
    name: 'notice',
    currentIcon: Icons.notifications_active_outlined,
    icons: [
      IconCandidate.icon(
        'notifications_active_outlined',
        Icons.notifications_active_outlined,
      ),
      IconCandidate.icon('repeat', Icons.repeat),
      IconCandidate.icon('autorenew', Icons.autorenew),
      IconCandidate.icon('sync', Icons.sync),
      IconCandidate.icon('loop', Icons.loop),
    ],
  ),
  IconContext(
    section: 'block',
    name: 'show_all',
    currentIcon: Icons.visibility,
    icons: [
      IconCandidate.icon('visibility', Icons.visibility),
      IconCandidate.icon('visibility_outlined', Icons.visibility_outlined),
    ],
  ),
];
