import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Duplicate review group entry for UI display.
final class DuplicateReviewGroup {
  const DuplicateReviewGroup({
    required this.sha256,
    required this.tracks,
    this.sizesBytes = const {},
  });

  final String sha256;
  final List<Track> tracks;
  final Map<String, int> sizesBytes;
}

/// Review screen for byte-identical duplicates.
///
/// Only hides duplicates from the library view or opens their folder; never
/// exposes any file-deletion action.
class DuplicateReviewView extends StatefulWidget {
  const DuplicateReviewView({
    required this.groups,
    required this.onKeepOnlyTrack,
    this.onOpenFolder,
    super.key,
  });

  final List<DuplicateReviewGroup> groups;
  final void Function(DuplicateReviewGroup group, Track kept) onKeepOnlyTrack;
  final ValueChanged<Uri>? onOpenFolder;

  @override
  State<DuplicateReviewView> createState() => _DuplicateReviewViewState();
}

class _DuplicateReviewViewState extends State<DuplicateReviewView> {
  final Set<String> _resolvedShas = <String>{};

  @override
  Widget build(BuildContext context) {
    final activeGroups = widget.groups
        .where((g) => !_resolvedShas.contains(g.sha256))
        .toList();

    return FScaffold(
      header: FHeader.nested(
        title: const Text('Duplicate Review'),
        prefixes: [
          FHeaderAction.back(onPress: () => Navigator.of(context).maybePop()),
        ],
      ),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (activeGroups.isEmpty)
            const FAlert(
              key: Key('duplicate_review_empty'),
              title: Text('No duplicate groups to review'),
            )
          else
            for (final group in activeGroups)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FCard(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final track in group.tracks)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        track.uri?.path ?? track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        '${track.format ?? 'AUDIO'} • ${track.bitrate ?? 0} kbps • ${group.sizesBytes[track.id] ?? 0} B',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                if (widget.onOpenFolder != null &&
                                    track.uri != null)
                                  FButton(
                                    size: FButtonSizeVariant.xs,
                                    variant: FButtonVariant.ghost,
                                    mainAxisSize: MainAxisSize.min,
                                    onPress: () =>
                                        widget.onOpenFolder!(track.uri!),
                                    child: const Text('Open in folder'),
                                  ),
                                const SizedBox(width: 6),
                                FButton(
                                  key: Key('dup_keep_${track.id}'),
                                  size: FButtonSizeVariant.xs,
                                  mainAxisSize: MainAxisSize.min,
                                  onPress: () {
                                    setState(
                                      () => _resolvedShas.add(group.sha256),
                                    );
                                    widget.onKeepOnlyTrack(group, track);
                                  },
                                  child: const Text('Keep this one'),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
