import '../../../core/language/localized_material.dart';

/// A single, non-overlapping portrait/chat layout. Session and input state are
/// owned by the caller, so changing the layout never creates a second chat.
class MascotFaceToFaceLayout extends StatelessWidget {
  const MascotFaceToFaceLayout({
    super.key,
    required this.portrait,
    required this.conversation,
    required this.showConversation,
  });

  final Widget portrait;
  final Widget conversation;
  final bool showConversation;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Center(
            key: const Key('mascot-face-portrait-region'),
            child: portrait,
          ),
        ),
        if (showConversation)
          Expanded(
            child: KeyedSubtree(
              key: const Key('mascot-face-chat-region'),
              child: conversation,
            ),
          ),
      ],
    );
  }
}
