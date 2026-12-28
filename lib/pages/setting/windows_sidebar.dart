import 'package:PiliPlus/common/widgets/windows_glass.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';
import 'package:prism_ui/icons/icons.dart' as g;
import 'package:prism_ui/prism_ui.dart' as p;

// All the glyphs share Prism's 24 dp grid. Detail strokes become cut-outs
// in the filled version when NavigationSidebar selects a destination.
const _icons = <SettingType, g.Glyph>{
  SettingType.styleSetting: g.Glyph([
    g.GlyphBox(3, 4, 21, 20, 4),
    g.GlyphPath('M9 4v16 M13 9h4 M13 13h3', role: g.GlyphRole.detail),
  ]),
  SettingType.privacySetting: g.Glyph([
    g.GlyphPath('M12 2.5 20 6v5q0 6-8 10.5Q4 17 4 11V6Z'),
    g.GlyphPath('m8.5 11.5 2.5 2.6 4.7-5', role: g.GlyphRole.detail),
  ]),
  SettingType.recommendSetting: g.Glyph([
    g.GlyphCircle(12, 12, 9.2),
    g.GlyphPath('m16 8-2.4 5.6L8 16l2.4-5.6Z', role: g.GlyphRole.detail),
  ]),
  SettingType.dynamicsSetting: g.Glyph([
    g.GlyphBox(3, 4, 21, 20, 4),
    g.GlyphPath('M7 9h10 M7 13h7 M7 16h4', role: g.GlyphRole.detail),
  ]),
  SettingType.videoSetting: g.Glyph([
    g.GlyphBox(2.5, 5, 21.5, 19, 4),
    g.GlyphPath('m10 9 5 3-5 3Z', role: g.GlyphRole.detail),
  ]),
  SettingType.playSetting: g.Glyph([
    g.GlyphCircle(12, 12, 9.2),
    g.GlyphPath('m10 8 6 4-6 4Z', role: g.GlyphRole.detail),
  ]),
  SettingType.dmSetting: g.Glyph([
    g.GlyphBox(2.5, 4.5, 21.5, 19.5, 4),
    g.GlyphPath(
      'M7 9h5 M16 9h1 M7 14.5h1 M12 14.5h5',
      role: g.GlyphRole.detail,
    ),
  ]),
  SettingType.replySetting: g.Glyph([
    g.GlyphPath('M8 18H7Q3 18 3 14V8Q3 4 7 4h10q4 0 4 4v6q0 4-4 4h-4l-5 3Z'),
    g.GlyphPath('M7.5 9h9 M7.5 13h6', role: g.GlyphRole.detail),
  ]),
  SettingType.extraSetting: g.Glyph([
    g.GlyphBox(3, 3, 10.5, 10.5, 2.3),
    g.GlyphBox(13.5, 3, 21, 10.5, 2.3),
    g.GlyphBox(3, 13.5, 10.5, 21, 2.3),
    g.GlyphBox(13.5, 13.5, 21, 21, 2.3),
  ]),
  SettingType.webdavSetting: g.Glyph([
    g.GlyphPath(
      'M7 18.5a5 5 0 0 1-1-9.9A6.3 6.3 0 0 1 18.2 10a4.3 4.3 0 0 1-.6 8.5Z',
    ),
    g.GlyphPath('M12 15V9m-2.5 2.5L12 9l2.5 2.5', role: g.GlyphRole.detail),
  ]),
  SettingType.about: g.Glyph([
    g.GlyphCircle(12, 12, 9.2),
    g.GlyphCircle(12, 7.5, .6, solid: true, role: g.GlyphRole.detail),
    g.GlyphPath('M11 11h1v5h1.4', role: g.GlyphRole.detail),
  ]),
};

class WindowsSettingsSidebar extends StatelessWidget {
  const WindowsSettingsSidebar({
    super.key,
    required this.selected,
    required this.onSelected,
    required this.expanded,
    required this.onToggle,
  });

  final SettingType selected;
  final ValueChanged<SettingType> onSelected;
  final bool expanded;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final types = _icons.keys.toList(growable: false);
    return Localizations.override(
      context: context,
      delegates: const [_PrismDelegate()],
      child: WindowsGlass(
        radius: expanded ? 24 : 22,
        panel: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: p.NavigationSidebar(
            key: const ValueKey('windows-settings-sidebar'),
            destinations: [
              for (final type in types)
                p.SidebarDestination(glyph: _icons[type]!, label: type.title),
            ],
            expanded: expanded,
            selectedIndex: types.indexOf(selected),
            onToggle: onToggle,
            onSelected: (index) => onSelected(types[index]),
          ),
        ),
      ),
    );
  }
}

class _PrismDelegate extends LocalizationsDelegate<p.UiLocalizations> {
  const _PrismDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<p.UiLocalizations> load(Locale locale) =>
      SynchronousFuture(const _Labels());

  @override
  bool shouldReload(_PrismDelegate old) => false;
}

class _Labels implements p.UiLocalizations {
  const _Labels();

  @override
  String get back => '返回';
  @override
  String get cancel => '取消';
  @override
  String get clearSearch => '清空搜索';
  @override
  String get close => '关闭';
  @override
  String get copy => '复制';
  @override
  String get cut => '剪切';
  @override
  String get dialog => '对话框';
  @override
  String get hidePassword => '隐藏密码';
  @override
  String get more => '更多';
  @override
  String get noSearchResults => '无结果';
  @override
  String get paste => '粘贴';
  @override
  String get reset => '重置';
  @override
  String get select => '选择';
  @override
  String get search => '搜索';
  @override
  String get selectAll => '全选';
  @override
  String get showLess => '收起侧栏';
  @override
  String get showMore => '展开侧栏';
  @override
  String get showPassword => '显示密码';
  @override
  String get sort => '排序';
  @override
  String get submit => '提交';
}
