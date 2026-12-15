// Renders TraceLayer attachments as LinkText chips and opens them
// through MediaViewer. Chips flow through PultMosaic so a long list of
// media kinds stays a column when short and grows into a two-column
// mosaic when it does not fit.

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'package:polyrutina/features/traces/application/trace_layer.dart';
import 'package:polyrutina/shared/presentation/pults/pult_mosaic.dart';
import 'package:polyrutina/shared/presentation/widgets/link_text.dart';

class TraceMediaRow extends StatelessWidget {
  final List<TraceFile> files;
  final double side;
  final double fontSize;
  final void Function(List<TraceFile> files, int index) onOpen;

  const TraceMediaRow({
    super.key,
    required this.files,
    required this.side,
    required this.fontSize,
    required this.onOpen,
  });

  static IconData _icon(String kind) {
    switch (kind) {
      case MediaKind.audio:
        return Icons.mic_none;
      case MediaKind.photo:
        return Icons.photo_camera_outlined;
      case MediaKind.video:
        return Icons.videocam_outlined;
      case MediaKind.geo:
        return Icons.place_outlined;
      case MediaKind.file:
      default:
        return Icons.attach_file;
    }
  }

  // Classify a file by its effective media kind: a generic `file`
  // whose extension names a photo, video, or audio counts as that
  // kind, matching how MediaViewer opens it.
  static const Set<String> _photoExt = {
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
    '.bmp',
    '.heic',
    '.heif',
  };
  static const Set<String> _videoExt = {
    '.mp4',
    '.mov',
    '.m4v',
    '.mkv',
    '.avi',
    '.webm',
  };
  static const Set<String> _audioExt = {
    '.mp3',
    '.m4a',
    '.aac',
    '.wav',
    '.ogg',
    '.flac',
    '.opus',
    '.oga',
  };

  String _effectiveKind(TraceFile f) {
    if (f.kind != MediaKind.file) return f.kind;
    final ext = p.extension(f.path.isEmpty ? f.name : f.path).toLowerCase();
    if (_photoExt.contains(ext)) return MediaKind.photo;
    if (_videoExt.contains(ext)) return MediaKind.video;
    if (_audioExt.contains(ext)) return MediaKind.audio;
    return MediaKind.file;
  }

  @override
  Widget build(BuildContext context) {
    // Group by effective media kind and show one chip per non-empty
    // kind. The chip carries the count and the kind's icon; tapping
    // it opens the viewer at the last file of that kind.
    final counts = <String, int>{};
    for (final f in files) {
      final kind = _effectiveKind(f);
      counts[kind] = (counts[kind] ?? 0) + 1;
    }
    if (counts.isEmpty) return const SizedBox.shrink();

    final chips = <Widget>[
      for (final kind in MediaKind.all)
        if ((counts[kind] ?? 0) > 0)
          LinkText(
            text: '${counts[kind]}',
            icon: _icon(kind),
            fontSize: fontSize,
            onTap: () {
              final idx = files.lastIndexWhere(
                (f) => _effectiveKind(f) == kind,
              );
              if (idx >= 0) onOpen(files, idx);
            },
          ),
    ];

    return PultMosaic(
      // LinkText has no fixed square: its height is the text height
      // and its width is the natural width of "icon count". Passing a
      // side-based tile size only matters for the mosaic's own width
      // cap; the actual chip is sized by its content. Media chips read
      // better as a row: they sit under a text field and flow to the
      // next line only when the field is narrow.
      tileSize: side * 0.6,
      spacing: side * 0.1,
      axis: PultMosaicAxis.row,
      children: chips,
    );
  }
}
