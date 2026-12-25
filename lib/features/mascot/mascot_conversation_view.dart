import 'package:hive/hive.dart';

import '../../services/storage_service.dart';

/// Presentation only. All three views retain the same conversation session.
enum MascotConversationView { chat, split, character }

const kMascotConversationViewKey = 'mascot_conversation_view_beta_v1';

/// Beta builds opt in at build time; release builds keep the normal chat.
const bool kMascotFaceToFaceBeta = bool.fromEnvironment(
  'IN4UP_FACE_TO_FACE_BETA',
  defaultValue: false,
);

class MascotConversationViewStore {
  const MascotConversationViewStore();

  MascotConversationView load() {
    try {
      if (Hive.isBoxOpen('settings')) {
        final raw = StorageService().getSetting<String>(kMascotConversationViewKey);
        for (final view in MascotConversationView.values) {
          if (view.name == raw) return view;
        }
      }
    } catch (_) {
      // An unavailable or corrupt preference never prevents the chat opening.
    }
    return MascotConversationView.chat;
  }

  Future<void> save(MascotConversationView view) async {
    try {
      if (Hive.isBoxOpen('settings')) {
        await StorageService().saveSetting(kMascotConversationViewKey, view.name);
      }
    } catch (_) {
      // Keep the selected view for the current session even if storage fails.
    }
  }
}
