import 'dart:async';

import 'package:core_domain/core_domain.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import 'package:app_ui/src/player_controller.dart';
import 'package:app_ui/src/widgets/glass_surface.dart';

/// Bottom-sheet editor for toggling section visibility and reordering
/// section order. Used by both [HomeView] and [LibraryView].
class LayoutEditorSheet extends StatelessWidget {
  const LayoutEditorSheet({
    required this.controller,
    required this.screenId,
    required this.title,
    super.key,
  });

  final PlayerController controller;
  final String screenId;
  final String title;

  static Future<void> show({
    required BuildContext context,
    required PlayerController controller,
    required String screenId,
    required String title,
  }) {
    return showFSheet<void>(
      context: context,
      side: FLayout.btt,
      mainAxisMaxRatio: 0.82,
      builder: (ctx) => LayoutEditorSheet(
        controller: controller,
        screenId: screenId,
        title: title,
      ),
    );
  }

  List<LayoutSectionConfig> _getSections() {
    if (screenId == 'sidebar') {
      return controller.sidebarLayoutConfig.sidebarSections.values.toList()
        ..sort((a, b) => a.order.compareTo(b.order));
    }
    final all = screenId == 'home'
        ? controller.homeLayoutConfig.homeSections
        : controller.libraryLayoutConfig.librarySections;
    return all.values.toList()..sort((a, b) => a.order.compareTo(b.order));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;
    final sections = _getSections();

    return GlassSurface(
      key: const Key('layout_editor_sheet'),
      borderRadius: BorderRadius.circular(20),
      opacity: 0.92,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: colors.foreground,
                ),
              ),
              const Spacer(),
              FButton(
                key: const Key('layout_close_btn'),
                variant: FButtonVariant.ghost,
                onPress: () => Navigator.of(context).pop(),
                child: const Icon(FLucideIcons.x, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Toggle to show/hide sections. Up/down arrows reorder.',
            style: TextStyle(fontSize: 12, color: colors.mutedForeground),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView.builder(
              itemCount: sections.length,
              itemBuilder: (context, index) {
                final section = sections[index];
                return _SectionRow(
                  section: section,
                  index: index,
                  onToggle: (visible) => _setVisible(index, visible),
                  onMoveUp: index > 0 ? () => _move(index, index - 1) : null,
                  onMoveDown: index < sections.length - 1
                      ? () => _move(index, index + 1)
                      : null,
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FButton(
              key: const Key('layout_reset_btn'),
              variant: FButtonVariant.outline,
              onPress: () => _resetDefaults(context),
              child: const Text('Reset to Defaults'),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FButton(
              key: const Key('layout_done_btn'),
              variant: FButtonVariant.primary,
              onPress: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  void _setVisible(int index, bool visible) {
    final sections = _getSections();
    final section = sections[index];
    if (screenId == 'sidebar') {
      unawaited(controller.setSidebarSectionVisible(section.id, visible));
    } else if (screenId == 'home') {
      controller.setHomeSectionVisible(section.id, visible);
    } else {
      controller.setLibrarySectionVisible(section.id, visible);
    }
  }

  void _move(int from, int to) {
    final sections = _getSections();
    final ordered = <String>[];
    for (var i = 0; i < sections.length; i++) {
      if (i == from) continue;
      ordered.add(sections[i].id);
      if (i == to) ordered.add(sections[from].id);
    }
    if (from > to) {
      ordered.insert(to, sections[from].id);
    } else {
      ordered.insert(to + 1, sections[from].id);
    }
    final idList = ordered.take(sections.length).toList();
    if (screenId == 'sidebar') {
      unawaited(controller.setSidebarSectionOrder(idList));
    } else if (screenId == 'home') {
      controller.setHomeSectionOrder(idList);
    } else {
      controller.setLibrarySectionOrder(idList);
    }
  }

  Future<void> _resetDefaults(BuildContext context) async {
    final defaults = LayoutConfig.defaults();
    if (screenId == 'sidebar') {
      final ids = defaults.visibleSidebarSections.map((s) => s.id).toList();
      await controller.setSidebarSectionOrder(ids);
      for (final id in defaults.sidebarSections.keys) {
        await controller.setSidebarSectionVisible(id, true);
      }
    } else if (screenId == 'home') {
      final ids = defaults.visibleHomeSections.map((s) => s.id).toList();
      await controller.setHomeSectionOrder(ids);
      for (final id in defaults.homeSections.keys) {
        await controller.setHomeSectionVisible(id, true);
      }
    } else {
      final ids = defaults.visibleLibrarySections.map((s) => s.id).toList();
      await controller.setLibrarySectionOrder(ids);
      for (final id in defaults.librarySections.keys) {
        await controller.setLibrarySectionVisible(id, true);
      }
    }
  }
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({
    required this.section,
    required this.index,
    required this.onToggle,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  final LayoutSectionConfig section;
  final int index;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final colors = context.theme.colors;

    return FTile(
      key: Key('layout_section_${section.id}'),
      prefix: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onMoveUp != null)
            FButton.icon(
              size: FButtonSizeVariant.xs,
              variant: FButtonVariant.ghost,
              onPress: onMoveUp,
              child: const Icon(FLucideIcons.chevronUp, size: 14),
            ),
          if (onMoveDown != null)
            FButton.icon(
              size: FButtonSizeVariant.xs,
              variant: FButtonVariant.ghost,
              onPress: onMoveDown,
              child: const Icon(FLucideIcons.chevronDown, size: 14),
            ),
        ],
      ),
      title: Text(
        section.label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: colors.foreground,
        ),
      ),
      subtitle: Text(
        '${section.visible ? 'Visible' : 'Hidden'} • #${index + 1}',
        style: TextStyle(fontSize: 11, color: colors.mutedForeground),
      ),
      suffix: FSwitch(value: section.visible, onChange: onToggle),
    );
  }
}
