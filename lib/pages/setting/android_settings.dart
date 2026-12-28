import 'package:PiliPlus/pages/setting/windows_routes.dart';
import 'package:material_ui/material_ui.dart';

/// A full-width route on phones in both orientations. Get/Android system
/// back continues to pop exactly one screen at a time.
class AndroidSettingsPage extends StatelessWidget {
  const AndroidSettingsPage({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => WindowsSettingsPane.mobileTheme(
    context,
    Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: child,
          ),
        ),
      ),
    ),
  );
}
