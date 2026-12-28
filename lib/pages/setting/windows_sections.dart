import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:material_ui/material_ui.dart';

/// Section boundaries in the original model lists. Unnamed, conditional and
/// newly added controls stay in their original order within the current group.
const _boundaries = <SettingType, Map<String, String>>{
  .styleSetting: {
    '显示窗口标题栏': '窗口',
    '横屏适配': '布局与侧边栏',
    '首页切换页面动画': '首页与导航栏',
    '显示粉丝勋章': '内容显示',
    '动态页启用瀑布流': '动态与消息',
    '顶/底栏收起类型': '页面行为',
    '图片质量': '图片与提示',
    '滑动动画弹簧参数': '交互',
  },
  .privacySetting: {'黑名单管理': '隐私与账号模式'},
  .recommendSetting: {
    '点赞率过滤': '内容过滤',
    '推荐屏蔽用户': '用户与视频',
    '屏蔽无权查看视频': '过滤范围',
    '推荐过滤说明': '说明',
  },
  .dynamicsSetting: {
    '动态展示': '显示',
    '动态关键词过滤': '动态过滤',
    '屏蔽带货动态': '屏蔽内容',
  },
  .videoSetting: {
    'CDN 设置': '网络与线路',
    '半屏默认画质': '画质与音质',
    '首选解码格式': '解码与输出',
    '缓冲大小': '缓冲',
    '自动同步': '同步',
  },
  .playSetting: {
    '自动播放': '自动播放与锁定',
    '双击快退/快进': '手势与鼠标',
    '提前初始化播放器': '视频预览与缩放',
    '视频页显示相关视频': '播放页',
    '播放器音量': '音量与快进',
    '自动启用字幕': '字幕与播放控制',
    '自动佩戴直播间粉丝牌': '直播',
    '竖屏扩大展示': '全屏与控件',
    '后台播放': '后台与画中画',
    '观看人数': '播放信息',
    '播放顺序': '播放偏好',
  },
  .dmSetting: {
    '启用点击弹幕': '操作',
    '弹幕行高': '弹幕显示',
    '高能进度条': '进度条',
  },
  .replySetting: {
    '记录评论': '记录与检查',
    '评论区搜索关键词': '评论区',
    '屏蔽带货评论': '评论过滤',
    '保留 UP 主自己的评论': '保留评论',
    '评论关键词过滤': '关键词与用户',
  },
  .extraSetting: {
    '空降助手': '播放辅助',
    '禁用 SSL 证书验证': '连接与链接',
    '点击当前页时回顶并刷新': '操作与刷新',
    '显示热门推荐': '推荐与搜索',
    '预览 Live Photo': '浏览与图片',
    '大家都在搜': '搜索与收藏',
    '启用HTTP/2': '网络与代理',
    '最大缓存大小': '存储与更新',
  },
};

const _appearance = <String, List<String>>{
  '': ['PrismUI 控件', '液态玻璃'],
  '主题与字体': ['主题模式', '纯黑主题', '应用主题', 'App字体设置', '界面缩放'],
  '导航': ['默认启动页', '首页标签页', 'Navbar编辑', '我的页卡片'],
};

typedef SettingsSection = ({String label, List<SettingsModel> items});

List<SettingsSection> groupWindowsSettings(
  SettingType type,
  List<SettingsModel> models,
) {
  final result = <SettingsSection>[];
  final remaining = models.toList();
  if (type == SettingType.styleSetting) {
    for (final group in _appearance.entries) {
      final items = <SettingsModel>[];
      for (final name in group.value) {
        final index = remaining.indexWhere((model) => model.title == name);
        if (index >= 0) items.add(remaining.removeAt(index));
      }
      if (items.isNotEmpty) result.add((label: group.key, items: items));
    }
  }
  final boundaries = _boundaries[type];
  List<SettingsModel>? group;
  for (final model in remaining) {
    final label = boundaries?[model.title];
    if (label != null || group == null) {
      group = [];
      result.add((label: label ?? '', items: group));
    }
    group.add(model);
  }
  return result;
}

class WindowsSettingsList extends StatelessWidget {
  const WindowsSettingsList({
    super.key,
    required this.type,
    required this.models,
    this.header,
    this.extra,
    this.footer,
  });

  final SettingType type;
  final List<SettingsModel> models;
  final Widget? header;
  final Widget? extra;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final sections = groupWindowsSettings(type, models);
    final start = header == null ? 0 : 1;
    final end = start + sections.length;
    final slim = MediaQuery.widthOf(context) < 530;
    return ListView.builder(
      key: PageStorageKey<SettingType>(type),
      padding: EdgeInsets.fromLTRB(slim ? 12 : 20, 12, slim ? 12 : 20, 48),
      itemCount: end + (footer == null ? 0 : 1),
      itemBuilder: (context, index) {
        if (index < start) return header!;
        if (index == end) return footer!;
        final section = sections[index - start];
        return WindowsSettingsGroup(
          label: section.label,
          children: [
            for (final item in section.items) item.widget,
            if (index == end - 1 && extra != null) extra!,
          ],
        );
      },
    );
  }
}

class WindowsSettingsGroup extends StatelessWidget {
  const WindowsSettingsGroup({
    super.key,
    this.label = '',
    this.indent = 52,
    this.dividers = true,
    required this.children,
  });
  final String label;
  final double indent;
  final bool dividers;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final divider = dark ? const Color(0xff383a3c) : const Color(0xffd9d9dd);
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
              child: Semantics(
                header: true,
                child: Text(
                  label,
                  style: theme.textTheme.titleSmall!.copyWith(
                    color: theme.colorScheme.outline,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          Material(
            color: theme.cardTheme.color,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, child) in children.indexed) ...[
                  if (dividers && index > 0)
                    Divider(
                      height: 1,
                      thickness: .7,
                      indent: indent,
                      endIndent: 18,
                      color: divider,
                    ),
                  child,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The same controls are shared with the original full-screen editors.
/// Desktop groups wrap them without duplicating callbacks or storage.
List<Widget> groupedEditorRows({
  required bool grouped,
  required List<Widget> children,
  String label = '',
  double indent = 52,
  bool dividers = true,
}) => grouped
    ? [
        WindowsSettingsGroup(
          label: label,
          indent: indent,
          dividers: dividers,
          children: children,
        ),
      ]
    : children;
