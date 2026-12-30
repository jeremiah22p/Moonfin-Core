import 'package:flutter/material.dart';

import '../../../util/platform_detection.dart';
import '../../widgets/modern_row.dart' show usesTvRows;

/// Wraps a category's first screen in the Settings panel. On a phone or a TV
/// the category pill above already names it, so that screen drops its title
/// bar. A TV keeps it for a screen with actions in it.
class SettingsCategoryRoot extends InheritedWidget {
  const SettingsCategoryRoot({super.key, required super.child});

  @override
  bool updateShouldNotify(SettingsCategoryRoot oldWidget) => false;
}

AppBar? buildSettingsAppBar(
  BuildContext context,
  Widget title, {
  List<Widget>? actions,
  Widget? leading,
}) {
  final hasActions = actions?.isNotEmpty ?? false;
  if ((PlatformDetection.useMobileUi || (usesTvRows && !hasActions)) &&
      context.getInheritedWidgetOfExactType<SettingsCategoryRoot>() != null) {
    return null;
  }
  return AppBar(
    title: title,
    actions: actions,
    automaticallyImplyLeading: !PlatformDetection.isTV,
    leading: PlatformDetection.isTV ? const SizedBox.shrink() : leading,
    leadingWidth: usesTvRows ? 0 : null,
    titleSpacing: usesTvRows ? 24 : null,
    scrolledUnderElevation: 0,
  );
}
