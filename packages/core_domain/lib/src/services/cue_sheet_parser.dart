/// A virtual track entry parsed from a `.cue` sheet.
final class CueTrackEntry {
  /// Creates a `.cue` track entry.
  const CueTrackEntry({
    required this.trackNumber,
    required this.title,
    required this.performer,
    required this.fileName,
    required this.start,
    this.end,
  });

  final int trackNumber;
  final String title;
  final String performer;
  final String fileName;
  final Duration start;
  final Duration? end;
}

/// Parses archival `.cue` sheets into virtual track intervals (75 frames/sec).
final class CueSheetParser {
  const CueSheetParser._();

  static final RegExp _fileRegex = RegExp(
    r'^FILE\s+"([^"]+)"',
    caseSensitive: false,
  );
  static final RegExp _titleRegex = RegExp(
    r'^TITLE\s+"([^"]+)"',
    caseSensitive: false,
  );
  static final RegExp _performerRegex = RegExp(
    r'^PERFORMER\s+"([^"]+)"',
    caseSensitive: false,
  );
  static final RegExp _trackRegex = RegExp(
    r'^TRACK\s+(\d+)\s+AUDIO',
    caseSensitive: false,
  );
  static final RegExp _index01Regex = RegExp(
    r'^INDEX\s+01\s+(\d+):(\d+):(\d+)',
    caseSensitive: false,
  );

  /// Parses [cueContent] into ordered [CueTrackEntry] items with computed `end` bounds.
  static List<CueTrackEntry> parse(String cueContent) {
    var albumPerformer = 'Unknown Artist';
    var currentFile = '';
    int? currentTrack;
    String? currentTitle;
    String? currentPerformer;
    Duration? currentStart;

    final rawEntries = <CueTrackEntry>[];

    void flushCurrent() {
      final trackNum = currentTrack;
      final trackStart = currentStart;
      if (trackNum != null && trackStart != null) {
        rawEntries.add(
          CueTrackEntry(
            trackNumber: trackNum,
            title:
                currentTitle ?? 'Track ${trackNum.toString().padLeft(2, '0')}',
            performer: currentPerformer ?? albumPerformer,
            fileName: currentFile,
            start: trackStart,
          ),
        );
      }
      currentTrack = null;
      currentTitle = null;
      currentPerformer = null;
      currentStart = null;
    }

    for (final rawLine in cueContent.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      final fileMatch = _fileRegex.firstMatch(line);
      if (fileMatch != null) {
        currentFile = fileMatch.group(1)!;
        continue;
      }

      final trackMatch = _trackRegex.firstMatch(line);
      if (trackMatch != null) {
        flushCurrent();
        currentTrack = int.tryParse(trackMatch.group(1)!);
        continue;
      }

      final titleMatch = _titleRegex.firstMatch(line);
      if (titleMatch != null) {
        if (currentTrack != null) {
          currentTitle = titleMatch.group(1);
        }
        continue;
      }

      final performerMatch = _performerRegex.firstMatch(line);
      if (performerMatch != null) {
        if (currentTrack != null) {
          currentPerformer = performerMatch.group(1);
        } else {
          albumPerformer = performerMatch.group(1)!;
        }
        continue;
      }

      final indexMatch = _index01Regex.firstMatch(line);
      if (indexMatch != null && currentTrack != null) {
        final mins = int.parse(indexMatch.group(1)!);
        final secs = int.parse(indexMatch.group(2)!);
        final frames = int.parse(indexMatch.group(3)!);
        final ms = (mins * 60 + secs) * 1000 + ((frames * 1000) / 75).round();
        currentStart = Duration(milliseconds: ms);
      }
    }
    flushCurrent();

    // Populate end bounds from the next track's start when sharing the same file.
    return [
      for (var i = 0; i < rawEntries.length; i++)
        CueTrackEntry(
          trackNumber: rawEntries[i].trackNumber,
          title: rawEntries[i].title,
          performer: rawEntries[i].performer,
          fileName: rawEntries[i].fileName,
          start: rawEntries[i].start,
          end:
              (i + 1 < rawEntries.length &&
                  rawEntries[i + 1].fileName == rawEntries[i].fileName)
              ? rawEntries[i + 1].start
              : null,
        ),
    ];
  }
}
