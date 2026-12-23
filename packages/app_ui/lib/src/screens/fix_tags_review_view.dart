import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

/// Non-destructive tag cleanup review queue. Updates library records only
/// (never writes back to audio files on disk).
class FixTagsReviewView extends StatefulWidget {
  const FixTagsReviewView({
    required this.proposals,
    required this.onAcceptProposal,
    super.key,
  });

  final List<TagProposal> proposals;
  final ValueChanged<TagProposal> onAcceptProposal;

  @override
  State<FixTagsReviewView> createState() => _FixTagsReviewViewState();
}

class _FixTagsReviewViewState extends State<FixTagsReviewView> {
  late final List<TagProposal> _items = List.of(widget.proposals);

  void _accept(int index) {
    final item = _items[index];
    setState(() {
      _items[index] = item.copyWith(status: TagProposalStatus.accepted);
    });
    widget.onAcceptProposal(item);
  }

  void _reject(int index) {
    setState(() {
      _items[index] = _items[index].copyWith(
        status: TagProposalStatus.rejected,
      );
    });
  }

  void _acceptAll() {
    for (var i = 0; i < _items.length; i++) {
      if (_items[i].status == TagProposalStatus.pending) {
        final item = _items[i];
        _items[i] = item.copyWith(status: TagProposalStatus.accepted);
        widget.onAcceptProposal(item);
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pending = _items
        .asMap()
        .entries
        .where((e) => e.value.status == TagProposalStatus.pending)
        .toList();

    return FScaffold(
      header: FHeader.nested(
        title: const Text('Fix Tags Review'),
        prefixes: [
          FHeaderAction.back(onPress: () => Navigator.of(context).maybePop()),
        ],
        suffixes: [
          if (pending.isNotEmpty)
            FButton(
              key: const Key('fix_tags_accept_all_btn'),
              size: FButtonSizeVariant.sm,
              mainAxisSize: MainAxisSize.min,
              onPress: _acceptAll,
              child: const Text('Accept all'),
            ),
        ],
      ),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (pending.isEmpty)
            const FAlert(
              key: Key('fix_tags_empty_state'),
              title: Text('No pending tag cleanups'),
            )
          else
            for (final entry in pending)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FCard(
                  key: Key('tag_proposal_${entry.value.trackId}'),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Before: ${entry.value.originalTitle} — ${entry.value.originalArtist}',
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'After: ${entry.value.proposedTitle} — ${entry.value.proposedArtist}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            FButton(
                              key: Key('tag_accept_${entry.value.trackId}'),
                              size: FButtonSizeVariant.xs,
                              mainAxisSize: MainAxisSize.min,
                              onPress: () => _accept(entry.key),
                              child: const Text('Accept'),
                            ),
                            const SizedBox(width: 8),
                            FButton(
                              key: Key('tag_reject_${entry.value.trackId}'),
                              size: FButtonSizeVariant.xs,
                              variant: FButtonVariant.outline,
                              mainAxisSize: MainAxisSize.min,
                              onPress: () => _reject(entry.key),
                              child: const Text('Reject'),
                            ),
                          ],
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
