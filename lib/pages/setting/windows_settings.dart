import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/setting/windows_routes.dart';
import 'package:PiliPlus/pages/setting/windows_sidebar.dart';
import 'package:PiliPlus/pages/setting/windows_theme.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/icons/icons.dart' as g;
import 'package:prism_ui/prism_ui.dart' as prism;

class WindowsSettings extends StatefulWidget {
  const WindowsSettings({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.child,
  });

  final SettingType selected;
  final ValueChanged<SettingType> onSelected;
  final Widget child;

  @override
  State<WindowsSettings> createState() => _WindowsSettingsState();
}

class _WindowsSettingsState extends State<WindowsSettings> {
  final _expanded = ValueNotifier(true);
  int _listRevision = 0;

  Future<void> _search(BuildContext pane) async {
    final category = widget.selected;
    await WindowsSettingsPane.open(pane, '/settingsSearch');
    if (!mounted || widget.selected != category) return;
    // Search edits the real settings. Recreate cached switches and summaries
    // on return, keeping the list position via its category PageStorageKey.
    // The independent WebDAV form and About page have no searchable entries.
    if (category != SettingType.webdavSetting &&
        category != SettingType.about) {
      setState(() => _listRevision++);
    }
  }

  @override
  void dispose() {
    _expanded.dispose();
    super.dispose();
  }

  void _select(SettingType type) {
    final base = ModalRoute.of(context);
    if (base != null && !base.isCurrent) {
      Navigator.of(context).popUntil((route) => route == base);
    }
    if (type != widget.selected) widget.onSelected(type);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final glass = prism.LiquidGlassScope.of(context);
    final localTheme = windowsSettingsTheme(theme);
    final background = localTheme.scaffoldBackgroundColor;
    final allowWide =
        MediaQuery.widthOf(context) >= WindowsSettingsPane.breakpoint;
    final motion = !MediaQuery.disableAnimationsOf(context);
    return Material(
      type: MaterialType.transparency,
      child: ColoredBox(
        color: glass
            ? background.withValues(alpha: dark ? .76 : .83)
            : background,
        child: SafeArea(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(WindowsSettingsPane.inset),
                child: ValueListenableBuilder(
                  valueListenable: _expanded,
                  builder: (context, expanded, _) => WindowsSettingsSidebar(
                    selected: widget.selected,
                    expanded: allowWide && expanded,
                    onToggle: allowWide
                        ? () => _expanded.value = !expanded
                        : null,
                    onSelected: _select,
                  ),
                ),
              ),
              Expanded(
                child: WindowsSettingsPane(
                  expanded: _expanded,
                  child: Material(
                    color: background,
                    child: Theme(
                      data: localTheme,
                      child: Builder(
                        builder: (context) {
                          void search() => _search(context);
                          return CallbackShortcuts(
                            bindings: {
                              const SingleActivator(
                                LogicalKeyboardKey.keyF,
                                control: true,
                              ): search,
                            },
                            child: Focus(
                              autofocus: true,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _Heading(
                                    title: widget.selected.title,
                                    onSearch: search,
                                  ),
                                  Expanded(
                                    child: ClipRect(
                                      child: TweenAnimationBuilder<double>(
                                        key: ValueKey(widget.selected),
                                        tween: Tween(begin: 0, end: 1),
                                        duration: motion
                                            ? const Duration(milliseconds: 220)
                                            : Duration.zero,
                                        curve: Curves.easeOutCubic,
                                        builder: (context, t, page) => Opacity(
                                          opacity: t,
                                          child: FractionalTranslation(
                                            translation: Offset(
                                              .055 * (1 - t),
                                              0,
                                            ),
                                            child: page,
                                          ),
                                        ),
                                        child: IconTheme.merge(
                                          data: const IconThemeData(size: 21),
                                          child: KeyedSubtree(
                                            key: ValueKey(_listRevision),
                                            child: widget.child,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, required this.onSearch});
  final String title;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                style: Theme.of(context).textTheme.titleLarge!.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.2,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onSearch,
            tooltip: '搜索设置  Ctrl+F',
            icon: const g.GlyphIcon(g.Glyphs.search, size: 21),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            tooltip: '返回  Esc',
            icon: const Icon(Icons.close_rounded, size: 22),
          ),
        ],
      ),
    );
  }
}
