import 'package:flutter/material.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../preference/preference_constants.dart';

/// The Atlas panel's fill, which an open tab shares to read as joined to it.
const kAtlasPanelColor = Color(0xFF1B1F26);

/// Atlas is a solid bar. The navbar color still tints it, at the strength
/// its opacity setting gives the classic pill.
Color atlasBarColor(Color navbarColor, double opacity) => Color.alphaBlend(
  navbarColor.withValues(alpha: opacity * 0.35),
  const Color(0xFF0C0E12),
).withValues(alpha: 0.92);

/// A nav bar on the glass pane a theme's glass navSurface asks for, at the
/// user's Glass Quality. [fallback] shows where the device draws no glass.
Widget navGlassPane({
  required double radius,
  required Color fallback,
  Widget? child,
  bool reinforced = false,
}) => glassPane(
  tier: GlassSettings.tier,
  fallbackColor: fallback,
  cornerRadius: radius,
  reinforced: reinforced,
  shadow: true,
  child: child,
);

/// [child] on a [navGlassPane] when the theme's navSurface is glass.
Widget onNavGlass({
  required double radius,
  required Color fallback,
  required Widget child,
  bool reinforced = false,
}) => AppColorScheme.navSurface == ThemeNavSurface.glass
    ? navGlassPane(
        radius: radius,
        fallback: fallback,
        reinforced: reinforced,
        child: child,
      )
    : child;

/// The theme's nav border, left off a pixel theme, where it belongs to the
/// pixel chrome the app's own bars don't draw.
BorderSide? navBorderUnlessPixel() =>
    AppColorScheme.isPixel ? null : AppColorScheme.navBorder;

/// The soft scrim Tabline's tabs sit on.
const kTablineScrim = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xBF000000), Color(0x59000000), Color(0x00000000)],
  stops: [0, 0.55, 1],
);

/// Tells the toolbar buttons under it which top bar style draws them.
class NavButtonStyle extends InheritedWidget {
  const NavButtonStyle({super.key, required this.style, required super.child});

  final TopNavbarStyle style;

  static TopNavbarStyle of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NavButtonStyle>()?.style ??
      TopNavbarStyle.classic;

  @override
  bool updateShouldNotify(NavButtonStyle oldWidget) => oldWidget.style != style;
}

/// A Tabline tab: a bare label. Focus puts it in a white pill, and the page on
/// screen keeps a faint one.
class TablineTabLabel extends StatelessWidget {
  const TablineTabLabel({
    super.key,
    required this.label,
    required this.focused,
    this.selected = false,
    this.hovered = false,
    this.badgeCount = 0,
    required this.fontSize,
  });

  final String label;
  final bool focused;
  final bool selected;
  final bool hovered;
  final int badgeCount;
  final double fontSize;

  static const _duration = Duration(milliseconds: 150);

  @override
  Widget build(BuildContext context) {
    final Color color;
    if (focused) {
      color = const Color(0xFF141414);
    } else if (selected) {
      color = Colors.white;
    } else {
      color = Colors.white.withValues(alpha: hovered ? 0.9 : 0.7);
    }
    return Center(
      child: AnimatedContainer(
        duration: _duration,
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
        decoration: BoxDecoration(
          color: focused
              ? Colors.white
              : Colors.white.withValues(alpha: selected ? 0.16 : 0),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: fontSize,
                height: 1.3,
                // One weight, so the tabs beside it hold still.
                fontWeight: FontWeight.w600,
                shadows: focused
                    ? null
                    : const [Shadow(color: Color(0x99000000), blurRadius: 6)],
              ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 6),
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFFE53935),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The Tabline label size, which follows the classic labels' platform split.
double tablineFontSize({required bool isMobile, required bool isTV}) =>
    isMobile ? 15.0 : (isTV ? 17.0 : 18.0);
