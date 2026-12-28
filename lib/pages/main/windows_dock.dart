import 'package:PiliPlus/common/widgets/windows_glass.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/icons/icons.dart' as glyph;
import 'package:prism_ui/prism_ui.dart' as prism;

/// Keeps the app controller responsible for tab selection, refresh and badges.
class WindowsDock extends StatefulWidget {
  const WindowsDock({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.account,
    required this.accountLabel,
    required this.onAccount,
    required this.onMessages,
    this.messages,
    required this.onSearch,
    required this.onSettings,
    this.hideLabels = false,
  });

  final List<({String label, Widget icon})> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget account;
  final String accountLabel;
  final VoidCallback onAccount;
  final VoidCallback onMessages;
  final Widget? messages;
  final VoidCallback onSearch;
  final VoidCallback onSettings;
  final bool hideLabels;

  @override
  State<WindowsDock> createState() => _WindowsDockState();
}

class _WindowsDockState extends State<WindowsDock> {
  bool? _expanded;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final expanded =
        width >= 720 && (_expanded ?? (!widget.hideLabels && width >= 1080));
    final colors = Theme.of(context).colorScheme;
    final motion = !MediaQuery.disableAnimationsOf(context);
    final duration = motion ? const Duration(milliseconds: 230) : Duration.zero;
    final scale = MediaQuery.textScalerOf(context).scale(14);
    final height = 44.0 + (scale - 14).clamp(0, 48);
    final radius = BorderRadius.circular(19);

    Widget item(
      String label,
      Widget icon,
      VoidCallback onTap, {
      bool selected = false,
    }) {
      return Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Tooltip(
          message: expanded ? '' : label,
          excludeFromSemantics: true,
          child: prism.PressRegion(
            onTap: onTap,
            shape: RoundedRectangleBorder(borderRadius: radius),
            overlay: prism.PressRegion.pressOverlay,
            child: SizedBox(
              height: height,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.centerLeft,
                  minWidth: 154,
                  maxWidth: 154,
                  child: ExcludeSemantics(
                    child: SizedBox(
                      height: height,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 46,
                            child: IconTheme.merge(
                              data: IconThemeData(
                                size: 23,
                                color: selected
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                              ),
                              child: Center(child: icon),
                            ),
                          ),
                          Expanded(
                            child: AnimatedOpacity(
                              duration: duration,
                              opacity: expanded ? 1 : 0,
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: selected
                                      ? colors.primary
                                      : colors.onSurface,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final tabs = widget.destinations;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      child: Center(
        widthFactor: 1,
        child: AnimatedContainer(
          width: expanded ? 170 : 62,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: WindowsGlass(
            radius: 30,
            child: Material(
              type: MaterialType.transparency,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    item(
                      widget.accountLabel,
                      ExcludeFocus(child: IgnorePointer(child: widget.account)),
                      widget.onAccount,
                    ),
                    if (widget.messages case final messages?)
                      item(
                        '消息',
                        ExcludeFocus(child: IgnorePointer(child: messages)),
                        widget.onMessages,
                      ),
                    item(
                      '搜索',
                      const glyph.GlyphIcon(glyph.Glyphs.search),
                      widget.onSearch,
                    ),
                    const _DockDivider(),
                    Stack(
                      children: [
                        if (tabs.isNotEmpty)
                          AnimatedPositioned(
                            duration: duration,
                            curve: Curves.easeOutCubic,
                            top: widget.selectedIndex * (height + 4),
                            left: 0,
                            right: 0,
                            height: height,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: .13),
                                border: Border.all(
                                  color: colors.primary.withValues(alpha: .11),
                                ),
                                borderRadius: radius,
                              ),
                            ),
                          ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 4,
                          children: [
                            for (final (i, tab) in tabs.indexed)
                              SizedBox(
                                height: height,
                                child: item(
                                  tab.label,
                                  tab.icon,
                                  () => widget.onSelected(i),
                                  selected: i == widget.selectedIndex,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const _DockDivider(),
                    item(
                      '设置',
                      const Icon(Icons.settings_outlined),
                      widget.onSettings,
                    ),
                    if (width >= 720)
                      item(
                        expanded ? '收起侧栏' : '展开侧栏',
                        glyph.GlyphIcon(glyph.Glyphs.sidebar(expanded ? 1 : 0)),
                        () => setState(() => _expanded = !expanded),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DockDivider extends StatelessWidget {
  const _DockDivider();

  @override
  Widget build(BuildContext context) => Divider(
    height: 17,
    indent: 9,
    endIndent: 9,
    thickness: .7,
    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .14),
  );
}
