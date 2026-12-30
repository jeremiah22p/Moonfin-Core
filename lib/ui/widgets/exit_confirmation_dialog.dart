import 'package:flutter/material.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../l10n/app_localizations.dart';
import '../../util/app_exit.dart';
import '../../util/focus/key_event_utils.dart';
import '../util/dusk_labels.dart';
import 'dusk_night.dart';
import 'modern_row.dart' show usesTvRows;
import 'navigation_layout.dart';
import 'overlay_sheet.dart';

bool _exitDialogVisible = false;

Future<void> showExitConfirmationDialog(BuildContext context) async {
  if (_exitDialogVisible) return;
  _exitDialogVisible = true;
  final l10n = AppLocalizations.of(context);
  final cancelFocus = FocusNode(debugLabel: 'ExitDialogCancel');
  try {
    final result = await OverlaySheetController.show<bool>(
      context,
      initialFocusNode: cancelFocus,
      barrierColor: usesTvRows ? const Color(0xD904060F) : null,
      builder: (sheetContext) => _ExitConfirmationContent(
        title: usesTvRows ? DuskLabels.exitTitle : l10n.exitApp,
        message: usesTvRows
            ? DuskLabels.exitMessage
            : l10n.exitAppConfirmation,
        cancelLabel: usesTvRows ? DuskLabels.exitStay : l10n.cancel,
        exitLabel: usesTvRows ? DuskLabels.exitLeave : l10n.exit,
        cancelFocus: cancelFocus,
        onCancel: () => OverlaySheetController.closeAdaptive<bool>(
          sheetContext,
          result: false,
        ),
        onExit: () => OverlaySheetController.closeAdaptive<bool>(
          sheetContext,
          result: true,
        ),
      ),
    );
    if (result == true) {
      await AppExit.closeApp();
    } else if (!usesTvRows) {
      // On a TV this opens from the tabs, and closing it goes back to them.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final focusAvatar = NavigationLayout.focusNavbarAvatarNotifier.value;
        if (focusAvatar != null) {
          focusAvatar();
          return;
        }
        NavigationLayout.focusNavbarNotifier.value?.call();
      });
    }
  } finally {
    _exitDialogVisible = false;
    cancelFocus.dispose();
  }
}

class _ExitConfirmationContent extends StatefulWidget {
  final String title;
  final String message;
  final String cancelLabel;
  final String exitLabel;
  final FocusNode cancelFocus;
  final VoidCallback onCancel;
  final VoidCallback onExit;

  const _ExitConfirmationContent({
    required this.title,
    required this.message,
    required this.cancelLabel,
    required this.exitLabel,
    required this.cancelFocus,
    required this.onCancel,
    required this.onExit,
  });

  @override
  State<_ExitConfirmationContent> createState() =>
      _ExitConfirmationContentState();
}

class _ExitConfirmationContentState extends State<_ExitConfirmationContent> {
  final _exitFocus = FocusNode(debugLabel: 'ExitDialogExit');

  @override
  void dispose() {
    _exitFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (usesTvRows) return _buildNight();
    final glass = AppColorScheme.isGlass;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 500),
      child: Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: glass ? const Color(0xD90E1117) : AppColorScheme.surface,
          borderRadius: AppRadius.circular(glass ? 20 : 16),
          border: glass
              ? const Border.fromBorderSide(
                  BorderSide(color: Color(0x33FFFFFF), width: 1),
                )
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.exit_to_app_rounded,
              size: 40,
              color: AppColorScheme.accent,
            ),
            const SizedBox(height: 24),
            Text(
              widget.title,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: AppColorScheme.onSurface,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w400,
                color: AppColorScheme.onSurface.withValues(alpha: 0.7),
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ExitDialogButton(
                  label: widget.cancelLabel,
                  focusNode: widget.cancelFocus,
                  autofocus: true,
                  onPressed: widget.onCancel,
                ),
                const SizedBox(width: 16),
                _ExitDialogButton(
                  label: widget.exitLabel,
                  focusNode: _exitFocus,
                  onPressed: widget.onExit,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// A piece of Dusk's evening sky, with its star over the question.
  Widget _buildNight() => Container(
    width: 420,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: DuskNight.line),
      boxShadow: const [
        BoxShadow(
          color: Color(0x99000000),
          blurRadius: 48,
          offset: Offset(0, 18),
        ),
      ],
    ),
    child: DuskNightSky(
      star: const Offset(0.5, 0.21),
      starSize: 190,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(36, 112, 36, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 26,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: Colors.white,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                height: 1.4,
                fontWeight: FontWeight.w400,
                color: Colors.white.withValues(alpha: 0.68),
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: 26),
            Row(
              children: [
                Expanded(
                  child: _ExitDialogButton(
                    label: widget.cancelLabel,
                    focusNode: widget.cancelFocus,
                    autofocus: true,
                    onPressed: widget.onCancel,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ExitDialogButton(
                    label: widget.exitLabel,
                    focusNode: _exitFocus,
                    onPressed: widget.onExit,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _ExitDialogButton extends StatefulWidget {
  final String label;
  final FocusNode focusNode;
  final VoidCallback onPressed;
  final bool autofocus;

  const _ExitDialogButton({
    required this.label,
    required this.focusNode,
    required this.onPressed,
    this.autofocus = false,
  });

  @override
  State<_ExitDialogButton> createState() => _ExitDialogButtonState();
}

class _ExitDialogButtonState extends State<_ExitDialogButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onFocusChange: (f) => setState(() => _focused = f),
      onKeyEvent: (node, event) => handleOneShotSelect(event, widget.onPressed),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: Container(
          alignment: usesTvRows ? Alignment.center : null,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
            color: _focused
                ? (usesTvRows ? DuskNight.warm : AppColorScheme.onSurface)
                : (usesTvRows ? Colors.white : AppColorScheme.onSurface)
                      .withValues(alpha: 0.1),
            borderRadius: AppRadius.circular(8),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: usesTvRows ? 16 : 18,
              fontWeight: usesTvRows ? FontWeight.w600 : FontWeight.w500,
              color: _focused
                  ? AppColors.black
                  : usesTvRows
                  ? Colors.white
                  : AppColorScheme.onSurface,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }
}
