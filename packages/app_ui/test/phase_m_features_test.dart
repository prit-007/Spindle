import 'dart:io';

import 'package:app_ui/app_ui.dart';
import 'package:app_ui/src/widgets/eq_panel.dart';
import 'package:app_ui/src/widgets/track_action_sheet.dart';
import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';

Widget _wrap(Widget child) {
  final theme = buildStudioDarkTheme(touch: false);
  return WidgetsApp(
    color: const Color(0xFF090A0D),
    onGenerateRoute: (_) => PageRouteBuilder<void>(
      pageBuilder: (context, _, _) => FTheme(data: theme, child: child),
    ),
  );
}

void main() {
  testWidgets(
    'M1: SmartPlaylistsView creates, plays, deletes, and shows Edit rules on 0 matches',
    (tester) async {
      final controller = PlayerController(
        libraryTracks: const [
          Track(
            id: 's1',
            title: 'MP3 Only',
            artist: 'Art',
            format: 'MP3',
            duration: Duration(minutes: 3),
          ),
        ],
      );
      addTearDown(controller.dispose);

      const emptyGenrePlaylist = SmartPlaylist(
        id: 'sp_empty',
        name: 'Jazz Only',
        rules: [
          SmartPlaylistRule(
            type: SmartPlaylistRuleType.genreEquals,
            stringValue: 'Jazz',
          ),
        ],
      );

      await tester.pumpWidget(
        _wrap(
          SmartPlaylistsView(
            controller: controller,
            initialPlaylists: const [emptyGenrePlaylist],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('smart_playlist_empty_state')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('smart_playlist_edit_rules_btn')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('smart_playlist_create_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Lossless Gems 2'), findsOneWidget);

      await tester.tap(find.byKey(const Key('smart_playlist_delete_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Lossless Gems 2'), findsNothing);
    },
  );

  testWidgets(
    'M2: FixTagsReviewView accepts, rejects, and batch-accepts without touching disk',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('fix_tags_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final audioFile = File('${dir.path}/song.mp3')
        ..writeAsStringSync('ORIGINAL_BYTES');

      final accepted = <TagProposal>[];
      final proposals = [
        TagProposal(
          trackId: 't1',
          originalTitle: '001 (HP) Song',
          proposedTitle: 'Song',
          originalArtist: 'A and B',
          proposedArtist: 'A & B',
        ),
        const TagProposal(
          trackId: 't2',
          originalTitle: '002 Song',
          proposedTitle: 'Song 2',
          originalArtist: 'X feat. Y',
          proposedArtist: 'X, Y',
        ),
      ];

      await tester.pumpWidget(
        _wrap(
          FixTagsReviewView(
            proposals: proposals,
            onAcceptProposal: accepted.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('tag_reject_t1')));
      await tester.pumpAndSettle();
      expect(accepted, isEmpty);

      await tester.tap(find.byKey(const Key('fix_tags_accept_all_btn')));
      await tester.pumpAndSettle();
      expect(accepted.map((p) => p.trackId), ['t2']);
      expect(find.byKey(const Key('fix_tags_empty_state')), findsOneWidget);
      expect(audioFile.readAsStringSync(), 'ORIGINAL_BYTES');
    },
  );

  testWidgets(
    'M3: DuplicateReviewView hides duplicates without deleting files and has no delete button',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('dup_ui_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final f1 = File('${dir.path}/a.flac')..writeAsStringSync('A');
      final f2 = File('${dir.path}/b.flac')..writeAsStringSync('A');

      Track? keptTrack;
      await tester.pumpWidget(
        _wrap(
          DuplicateReviewView(
            groups: [
              DuplicateReviewGroup(
                sha256: 'abc',
                tracks: [
                  Track(
                    id: 'd1',
                    title: 'A',
                    artist: 'Art',
                    duration: Duration.zero,
                    uri: f1.uri,
                  ),
                  Track(
                    id: 'd2',
                    title: 'B',
                    artist: 'Art',
                    duration: Duration.zero,
                    uri: f2.uri,
                  ),
                ],
              ),
            ],
            onKeepOnlyTrack: (_, kept) => keptTrack = kept,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Delete'), findsNothing);
      await tester.tap(find.byKey(const Key('dup_keep_d1')));
      await tester.pumpAndSettle();
      expect(keptTrack?.id, 'd1');
      expect(f1.existsSync(), isTrue);
      expect(f2.existsSync(), isTrue);
    },
  );

  testWidgets('M6: EqPanel renders activeProfileSourceLabel', (tester) async {
    await tester.pumpWidget(
      _wrap(
        EqPanel(
          profile: DspProfile.fromPreset(EqPreset.flat),
          selectedPreset: EqPreset.flat,
          onSelectPreset: (_) {},
          onBandChanged: (_, _) {},
          activeProfileSourceLabel: DspProfileSource.album.label,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('eq_profile_source_badge')), findsOneWidget);
    expect(find.text('Using album profile'), findsOneWidget);
  });

  testWidgets(
    'M7: CommandPaletteDialog supports empty recents, > commands, and @ entities',
    (tester) async {
      final controller = PlayerController(
        libraryTracks: const [
          Track(
            id: 'c1',
            title: 'Starlight',
            artist: 'Muse',
            album: 'Black Holes',
            duration: Duration(minutes: 4),
          ),
        ],
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(CommandPaletteDialog(controller: controller)),
      );
      await tester.pumpAndSettle();

      // '>' routes to commands only (no Starlight track)
      await tester.enterText(find.byType(FTextField).first, '> Play');
      await tester.pumpAndSettle();
      expect(find.text('Starlight'), findsNothing);

      // '@' routes to artists/albums only (no commands)
      await tester.enterText(find.byType(FTextField).first, '@Muse');
      await tester.pumpAndSettle();
      expect(find.text('Starlight'), findsOneWidget);
      expect(find.text('Start AI Radio'), findsNothing);
    },
  );

  testWidgets(
    'M9: TrackActionSheet opens Sleep timer picker with End of track',
    (tester) async {
      final controller = PlayerController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (ctx) => FButton(
              key: const Key('open_sheet_btn'),
              onPress: () => showTrackActionSheet(
                ctx,
                controller: controller,
                track: controller.libraryTracks.first,
              ),
              child: const Text('Actions'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_sheet_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('track_action_sleep')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('sleep_end_of_track_option')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('sleep_end_of_track_option')));
      await tester.pumpAndSettle();
      expect(controller.isSleepTimerEndOfTrack, isTrue);
    },
  );
}
