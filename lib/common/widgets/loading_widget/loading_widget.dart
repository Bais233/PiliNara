import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/loading_widget/m3e_loading_indicator.dart';
import 'package:PiliPlus/common/widgets/windows_prism.dart';
import 'package:material_ui/material_ui.dart';

const Widget m3eLoading = Center(
  child: WinLoading(original: M3ELoadingIndicator()),
);

const Widget linearLoading = SliverToBoxAdapter(child: WinProgress());

const Widget scrollableError = CustomScrollView(slivers: [HttpError()]);

Widget scrollErrorWidget({
  String? errMsg,
  VoidCallback? onReload,
  ScrollController? controller,
}) => CustomScrollView(
  controller: controller,
  slivers: [
    HttpError(
      errMsg: errMsg,
      onReload: onReload,
    ),
  ],
);
