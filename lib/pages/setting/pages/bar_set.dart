import 'package:PiliPlus/common/widgets/windows_prism.dart';
import 'package:PiliPlus/common/widgets/pair.dart';
import 'package:PiliPlus/common/widgets/reorder_mixin.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/models/common/enum_with_label.dart';
import 'package:PiliPlus/pages/setting/windows_routes.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class BarSetPage extends StatefulWidget {
  const BarSetPage({super.key});

  @override
  State<BarSetPage> createState() => _BarSetPageState();
}

class _BarSetPageState extends State<BarSetPage> with ReorderMixin {
  late final String key;
  late final String title;
  late final List<Pair<EnumWithLabel, bool>> list;
  late EdgeInsets padding;

  @override
  void initState() {
    super.initState();
    final Map<String, dynamic> args = Get.arguments;
    key = args['key'];
    title = args['title'];
    final List? saved = GStorage.setting.get(key);
    final cache = saved != null && saved.isNotEmpty ? saved : null;
    list = (args['defaultBars'] as List<EnumWithLabel>)
        .map((e) => Pair(first: e, second: cache?.contains(e.index) ?? true))
        .toList();
    if (cache != null) {
      final cacheIndex = {for (int i = 0; i < cache.length; i++) cache[i]: i};
      list.sort((a, b) {
        final indexA = cacheIndex[a.first.index] ?? cacheIndex.length;
        final indexB = cacheIndex[b.first.index] ?? cacheIndex.length;
        return indexA.compareTo(indexB);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final viewPad = MediaQuery.viewPaddingOf(context);
    padding = .only(top: 10, right: viewPad.right + 34, bottom: viewPad.bottom);
  }

  void saveEdit() {
    GStorage.setting.put(
      key,
      list.where((e) => e.second).map((e) => e.first.index).toList(),
    );
    SmartDialog.showToast('保存成功，下次启动时生效');
  }

  void onReset() {
    Get.back();
    GStorage.setting.delete(key);
    SmartDialog.showToast('重置成功，下次启动时生效');
  }

  void onReorderItem(int oldIndex, int newIndex) {
    list.insert(newIndex, list.removeAt(oldIndex));
    setState(() {});
  }

  Widget _windowsEditor(BuildContext context, bool empty) {
    final theme = Theme.of(context);
    final divider = theme.brightness == Brightness.dark
        ? const Color(0xff383a3c)
        : const Color(0xffd9d9dd);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
      children: [
        Material(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: ReorderableListView.builder(
            shrinkWrap: true,
            primary: false,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: list.length,
            onReorderItem: onReorderItem,
            proxyDecorator: proxyDecorator,
            itemBuilder: (context, index) {
              final item = list[index];
              void change(bool? value) => setState(() => item.second = value!);
              return Column(
                key: ValueKey(item.first),
                children: [
                  if (index > 0)
                    Divider(
                      height: 1,
                      indent: 66,
                      endIndent: 18,
                      thickness: .7,
                      color: divider,
                    ),
                  ListTile(
                    contentPadding: const EdgeInsets.only(left: 8, right: 12),
                    title: Text(item.first.label),
                    onTap: () => change(!item.second),
                    leading: WinCheckbox(value: item.second, onChanged: change),
                    trailing: ReorderableDragStartListener(
                      key: ValueKey('drag-$index'),
                      index: index,
                      child: const MouseRegion(
                        cursor: SystemMouseCursors.grab,
                        child: Padding(
                          padding: EdgeInsets.all(10),
                          child: Icon(Icons.drag_handle_rounded, size: 22),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
          child: Semantics(
            liveRegion: true,
            child: Text(
              empty ? '至少保留一项才能保存' : '拖动右侧手柄排序，取消勾选可隐藏。保存后重启生效。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: empty
                    ? theme.colorScheme.error
                    : theme.colorScheme.outline,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final grouped = WindowsSettingsPane.grouped(context);
    final empty =
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.android) &&
        !list.any((item) => item.second);
    final page = SimpleScaffold(
      appBar: AppBar(
        title: Text('$title编辑'),
        actions: [
          TextButton(onPressed: onReset, child: const Text('重置')),
          TextButton(
            onPressed: empty ? null : saveEdit,
            child: const Text('保存'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: grouped
          ? _windowsEditor(context, empty)
          : ReorderableListView(
              onReorderItem: onReorderItem,
              proxyDecorator: proxyDecorator,
              footer: Padding(
                padding: padding,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(empty ? '至少保留一项才能保存' : '*长按拖动排序'),
                ),
              ),
              children: list
                  .map(
                    (e) => CheckboxListTile(
                      key: ValueKey(e.hashCode),
                      value: e.second,
                      onChanged: (bool? value) {
                        e.second = value!;
                        setState(() {});
                      },
                      title: Text(e.first.label),
                      secondary: const Icon(Icons.drag_indicator_rounded),
                    ),
                  )
                  .toList(),
            ),
    );
    return WindowsSettingsPane.mobileTheme(context, page);
  }
}
