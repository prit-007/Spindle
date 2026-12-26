import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

void main() {
  group('LayoutConfig.defaults', () {
    test('creates the 4 default home sections visible and ordered', () {
      final config = LayoutConfig.defaults();
      final visible = config.visibleHomeSections;
      expect(visible.length, 4);
      expect(visible.map((s) => s.id), [
        'jump_back_in',
        'quick_picks',
        'on_rotation',
        'sonic_mixes',
      ]);
      expect(visible.map((s) => s.order), [0, 1, 2, 3]);
      expect(visible.every((s) => s.visible), isTrue);
      expect(config.homeSections.length, 8);
    });

    test('creates all library sections visible and ordered', () {
      final config = LayoutConfig.defaults();
      final visible = config.visibleLibrarySections;
      expect(visible.length, 7);
      expect(visible.map((s) => s.id), [
        'recently_played',
        'most_played',
        'tracks',
        'albums',
        'artists',
        'playlists',
        'folders',
      ]);
      expect(visible.map((s) => s.order), [0, 1, 2, 3, 4, 5, 6]);
      expect(visible.every((s) => s.visible), isTrue);
    });

    test('creates sidebar nav items visible and ordered', () {
      final config = LayoutConfig.defaults();
      final visible = config.visibleSidebarSections;
      expect(visible.length, 4);
      expect(visible.map((s) => s.id), [
        'home',
        'library',
        'search',
        'settings',
      ]);
      expect(visible.map((s) => s.order), [0, 1, 2, 3]);
      expect(visible.every((s) => s.visible), isTrue);
      expect(config.sidebarSections.length, 4);
    });
  });

  group('LayoutConfig serialization', () {
    test('round-trips through JSON', () {
      final original = LayoutConfig.defaults();
      final json = original.toJson();
      final restored = LayoutConfig.fromJson(json);
      expect(restored, original);
    });

    test('merges with defaults for missing sections', () {
      final json = <String, dynamic>{
        'homeSections': {
          'quick_picks': {
            'id': 'quick_picks',
            'label': 'Quick Picks',
            'visible': false,
            'order': 0,
          },
        },
        'librarySections': <String, dynamic>{},
      };
      final config = LayoutConfig.fromJson(json);

      // Missing sections should use defaults
      expect(config.homeSections['jump_back_in']?.visible, isTrue);
      expect(config.homeSections['pinned']?.visible, isFalse);

      // Overridden section should reflect JSON
      expect(config.homeSections['quick_picks']?.visible, isFalse);
      expect(config.homeSections['quick_picks']?.order, 0);
    });

    test('toJson contains all sections', () {
      final config = LayoutConfig.defaults();
      final json = config.toJson();
      expect((json['homeSections'] as Map).length, 8);
      expect((json['librarySections'] as Map).length, 7);
      expect((json['sidebarSections'] as Map).length, 4);
    });
  });

  group('visible sections filtering', () {
    test('hides sections with visible=false', () {
      final config = LayoutConfig.defaults().copyWith(
        homeSections: {
          ...LayoutConfig.defaults().homeSections,
          'sonic_mixes': const LayoutSectionConfig(
            id: 'sonic_mixes',
            label: 'Sonic Mixes',
            visible: false,
            order: 5,
          ),
        },
      );
      final visible = config.visibleHomeSections;
      expect(visible.any((s) => s.id == 'sonic_mixes'), isFalse);
      expect(visible.length, 3);
    });

    test('sorts visible sections by order', () {
      final config = LayoutConfig.defaults().copyWith(
        homeSections: {
          ...LayoutConfig.defaults().homeSections,
          'ai_picks': const LayoutSectionConfig(
            id: 'ai_picks',
            label: 'AI Picks for You',
            visible: true,
            order: -1,
          ),
          'pinned': const LayoutSectionConfig(
            id: 'pinned',
            label: 'Pinned',
            visible: true,
            order: 99,
          ),
        },
      );
      final visible = config.visibleHomeSections;
      expect(visible.first.id, 'ai_picks');
      expect(visible.last.id, 'pinned');
    });
  });

  group('LayoutSectionConfig copyWith', () {
    test('updates fields selectively', () {
      final original = const LayoutSectionConfig(
        id: 'test',
        label: 'Test',
        visible: true,
        order: 1,
      );
      final updated = original.copyWith(visible: false, order: 5);
      expect(updated.id, 'test');
      expect(updated.label, 'Test');
      expect(updated.visible, isFalse);
      expect(updated.order, 5);
    });
  });
}
