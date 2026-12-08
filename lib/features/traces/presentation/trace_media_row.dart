// Renders TraceLayer attachments as LinkText chips and opens them
// through MediaViewer.

import 'package:material_ui/material_ui.dart';

import 'package:polyrutina/features/traces/application/trace_layer.dart';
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

  @override
  Widget build(BuildContext context) {
    // Group by media kind and show one chip per non-empty kind.
    final counts = <String, int>{};
    for (final f in files) {
      counts[f.kind] = (counts[f.kind] ?? 0) + 1;
    }
    if (counts.isEmpty) return const SizedBox.shrink();

    return Wrap(
      alignment: WrapAlignment.end,
      spacing: side * 0.15,
      runSpacing: side * 0.1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final kind in MediaKind.all)
          if ((counts[kind] ?? 0) > 0)
            LinkText(
              text: '${counts[kind]}',
              icon: _icon(kind),
              fontSize: fontSize,
              onTap: () {
                final idx = files.lastIndexWhere((f) => f.kind == kind);
                if (idx >= 0) onOpen(files, idx);
              },
            ),
      ],
    );
  }
}
