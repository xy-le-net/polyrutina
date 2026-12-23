// Catalogue of icon contexts: every place where an icon is drawn, with
// the current icon and proposed alternatives. Shown in Rubka's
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
      IconCandidate.sign('dagger', '†'),
    ],
    icons: [
      IconCandidate.icon('construction', Icons.construction),
      IconCandidate.icon('build_outlined', Icons.build_outlined),
      IconCandidate.icon('handyman_outlined', Icons.handyman_outlined),
      IconCandidate.icon('architecture', Icons.architecture),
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
      IconCandidate.icon('insights_outlined', Icons.insights_outlined),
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
    ],
    icons: [
      IconCandidate.icon('help_outlined', Icons.help_outlined),
      IconCandidate.icon('warning_amber', Icons.warning_amber),
      IconCandidate.icon('error_outline', Icons.error_outline),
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
    ],
    icons: [
      IconCandidate.icon('edit_note', Icons.edit_note),
      IconCandidate.icon('edit_outlined', Icons.edit_outlined),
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
      IconCandidate.icon('history', Icons.history),
    ],
  ),

  // ── tallies (сечки) ───────────────────────────────────────────────
  IconContext(
    section: 'tally',
    name: 'tally_left',
    currentIcon: Icons.tag,
    icons: [
      IconCandidate.icon('tag', Icons.tag),
      IconCandidate.icon('list_alt', Icons.list_alt),
      IconCandidate.icon('receipt_long_outlined', Icons.receipt_long_outlined),
      IconCandidate.icon('format_list_numbered', Icons.format_list_numbered),
      IconCandidate.icon('checklist', Icons.checklist),
      IconCandidate.icon('edit_note', Icons.edit_note),
    ],
  ),
  IconContext(
    section: 'tally',
    name: 'tally_right',
    currentIcon: Icons.add,
    icons: [
      IconCandidate.icon('add', Icons.add),
      IconCandidate.icon('add_circle_outline', Icons.add_circle_outline),
      IconCandidate.icon('tag', Icons.tag),
      IconCandidate.icon('check', Icons.check),
      IconCandidate.icon('done', Icons.done),
      IconCandidate.icon('note_add_outlined', Icons.note_add_outlined),
      IconCandidate.icon('playlist_add', Icons.playlist_add),
    ],
  ),
  IconContext(
    section: 'tally',
    name: 'tally_plate',
    currentIcon: Icons.tag,
    icons: [
      IconCandidate.icon('tag', Icons.tag),
      IconCandidate.icon('confirmation_number_outlined', Icons.confirmation_number_outlined),
      IconCandidate.icon('list_alt', Icons.list_alt),
      IconCandidate.icon('receipt_long_outlined', Icons.receipt_long_outlined),
    ],
  ),

  // ── root pult ─────────────────────────────────────────────────────
  IconContext(
    section: 'root',
    name: 'root_pult',
    currentIcon: Icons.dashboard,
    icons: [
      IconCandidate.icon('dashboard', Icons.dashboard),
      IconCandidate.icon('apps_outlined', Icons.apps_outlined),
      IconCandidate.icon('grid_view', Icons.grid_view),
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
      IconCandidate.icon('tune', Icons.tune),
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
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'dlo',
    currentIcon: Icons.bug_report_outlined,
    icons: [
      IconCandidate.icon('bug_report_outlined', Icons.bug_report_outlined),
      IconCandidate.icon('warning_amber_outlined', Icons.warning_amber_outlined),
      IconCandidate.icon('troubleshoot', Icons.troubleshoot),
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'dlo_projection',
    currentIcon: Icons.broken_image,
    icons: [
      IconCandidate.icon('broken_image', Icons.broken_image),
      IconCandidate.icon('healing_outlined', Icons.healing_outlined),
      IconCandidate.icon('build_outlined', Icons.build_outlined),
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
      IconCandidate.icon('outbox_outlined', Icons.outbox_outlined),
    ],
  ),
  IconContext(
    section: 'rubka',
    name: 'import',
    currentIcon: Icons.download,
    icons: [
      IconCandidate.icon('download', Icons.download),
      IconCandidate.icon('file_download_outlined', Icons.file_download_outlined),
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
    ],
  ),
  IconContext(
    section: 'list',
    name: 'field_traces',
    currentIcon: Icons.text_snippet,
    icons: [
      IconCandidate.icon('text_snippet', Icons.text_snippet),
      IconCandidate.icon('notes_outlined', Icons.notes_outlined),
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
      IconCandidate.icon('subject', Icons.subject),
    ],
  ),

  // ── plate chips (media kinds) ─────────────────────────────────────
  IconContext(
    section: 'plate',
    name: 'media_audio',
    currentIcon: Icons.mic_none,
    icons: [
      IconCandidate.icon('mic_none', Icons.mic_none),
      IconCandidate.icon('mic', Icons.mic),
      IconCandidate.icon('graphic_eq', Icons.graphic_eq),
    ],
  ),
  IconContext(
    section: 'plate',
    name: 'media_photo',
    currentIcon: Icons.photo_camera_outlined,
    icons: [
      IconCandidate.icon('photo_camera_outlined', Icons.photo_camera_outlined),
      IconCandidate.icon('photo_camera', Icons.photo_camera),
      IconCandidate.icon('image_outlined', Icons.image_outlined),
    ],
  ),
  IconContext(
    section: 'plate',
    name: 'media_video',
    currentIcon: Icons.videocam_outlined,
    icons: [
      IconCandidate.icon('videocam_outlined', Icons.videocam_outlined),
      IconCandidate.icon('videocam', Icons.videocam),
      IconCandidate.icon('movie_outlined', Icons.movie_outlined),
    ],
  ),
  IconContext(
    section: 'plate',
    name: 'media_geo',
    currentIcon: Icons.place_outlined,
    icons: [
      IconCandidate.icon('place_outlined', Icons.place_outlined),
      IconCandidate.icon('place', Icons.place),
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
      IconCandidate.icon('calendar_today_outlined', Icons.calendar_today_outlined),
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