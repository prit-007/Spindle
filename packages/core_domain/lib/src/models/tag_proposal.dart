import 'package:core_domain/src/models/track.dart';
import 'package:core_domain/src/services/metadata_cleaner.dart';

enum TagProposalStatus { pending, accepted, rejected }

/// Proposed library-only tag cleanup for a [Track] (never writes to disk).
final class TagProposal {
  const TagProposal({
    required this.trackId,
    required this.originalTitle,
    required this.proposedTitle,
    required this.originalArtist,
    required this.proposedArtist,
    this.status = TagProposalStatus.pending,
  });

  final String trackId;
  final String originalTitle;
  final String proposedTitle;
  final String originalArtist;
  final String proposedArtist;
  final TagProposalStatus status;

  TagProposal copyWith({TagProposalStatus? status}) => TagProposal(
        trackId: trackId,
        originalTitle: originalTitle,
        proposedTitle: proposedTitle,
        originalArtist: originalArtist,
        proposedArtist: proposedArtist,
        status: status ?? this.status,
      );
}

/// Generates non-destructive [TagProposal] entries from messy metadata.
final class TagProposalGenerator {
  static final RegExp _featRe = RegExp(
    r'\s+(?:feat\.?|ft\.?|featuring)\s+',
    caseSensitive: false,
  );
  static final RegExp _andRe = RegExp(r'\s+and\s+', caseSensitive: false);

  static List<TagProposal> generate(List<Track> tracks) {
    final proposals = <TagProposal>[];
    for (final track in tracks) {
      final cleanTitle = MetadataCleaner.clean(track.title);
      final cleanArtist = _normalizeArtist(MetadataCleaner.clean(track.artist));
      if (cleanTitle != track.title || cleanArtist != track.artist) {
        proposals.add(
          TagProposal(
            trackId: track.id,
            originalTitle: track.title,
            proposedTitle: cleanTitle,
            originalArtist: track.artist,
            proposedArtist: cleanArtist,
          ),
        );
      }
    }
    return proposals;
  }

  static String _normalizeArtist(String raw) => raw
      .replaceAll(_featRe, ', ')
      .replaceAll(_andRe, ' & ')
      .trim();
}
