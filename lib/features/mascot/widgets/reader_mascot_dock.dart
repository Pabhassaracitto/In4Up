import '../../../core/language/localized_material.dart';
import '../lipsync/services/mascot_lip_sync_settings.dart';
import '../lipsync/widgets/sara_lip_sync_stage.dart';
import '../mascot_bubble_visibility.dart';
import '../mascot_skin_preference.dart';
import 'mascot_bubble.dart';
import 'sara_live_stage_sheet.dart';

/// A quiet reader entry, not the auto-expanding shell camera. The owning
/// reader reserves its chrome/selection space; this widget never watches or
/// consumes page gestures. Turning visuals off never touches audio playback.
class ReaderMascotDock extends StatelessWidget {
  const ReaderMascotDock({
    super.key,
    this.obscured = false,
    this.bottom = 12,
    this.top = 12,
    this.onTap,
  });

  final bool obscured;
  final double bottom;
  final double top;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        MascotBubbleVisibility.instance,
        MascotLipSyncSettings.instance,
        MascotSkinPreference.instance,
      ]),
      builder: (context, _) {
        if (obscured ||
            !MascotBubbleVisibility.instance.visible ||
            MascotLipSyncSettings.instance.isFocusMode ||
            MediaQuery.viewInsetsOf(context).bottom > 0) {
          // This widget lives directly in the reader's Stack. Returning an
          // unpositioned zero-size child makes a loosely constrained Stack
          // size itself to zero when all other children are Positioned — the
          // PDF disappears as soon as translation or selection hides Sara.
          // Keep the hidden branch positioned too, so it never determines
          // the size of the reader (also applies to the web reader).
          return const Positioned(left: 0, top: 0, child: SizedBox.shrink());
        }
        final label = context.uiText(
            onTap != null ? 'Hỏi Sara' : 'Khung cận cảnh khẩu hình Sara');
        return MascotStreamerDock(
          bottom: bottom + MediaQuery.paddingOf(context).bottom,
          top: top + MediaQuery.paddingOf(context).top,
          child: Tooltip(
            message: label,
            excludeFromSemantics: true,
            child: Semantics(
              button: true,
              label: label,
              excludeSemantics: true,
              onTap: onTap ?? () => showSaraLiveStageSheet(context),
              onLongPress: () => showSaraLiveStageSheet(context),
              child: SizedBox(
                key: const Key('reader-mascot-target'),
                width: 56,
                height: 56,
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onTap ?? () => showSaraLiveStageSheet(context),
                    onLongPress: () => showSaraLiveStageSheet(context),
                    child: SaraLipSyncStage(
                      surface: MascotLipSyncSurface.reading,
                      size: 56,
                      circularClip: false,
                      showCompanionGestures: false,
                      fallbackWhenHidden: Image.asset(
                        MascotSkinPreference.instance.skin.assetPath,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
