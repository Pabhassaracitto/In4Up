import 'mascot_intent_registry.dart';

/// Search matching is intentionally NOT used to authorize side effects.
/// Exact phrases only: unknown, quoted and compound commands require UI choice.
class MascotActionPolicy {
  static const commands = <String, String>{
    'mo lai pdf gan nhat': 'pdf_reopen_recent',
    'mo lai tep pdf gan nhat': 'pdf_reopen_recent',
    'reopen last pdf': 'pdf_reopen_recent',
    'reopen latest pdf': 'pdf_reopen_recent',
    'mo pdf': 'pdf_reader',
    'open pdf': 'pdf_reader',
    'mo trinh doc pdf': 'pdf_reader',
    'open pdf reader': 'pdf_reader',
    've trang chu': 'tab_home',
    'go home': 'tab_home',
    'mo tab doc': 'tab_read',
    'open read tab': 'tab_read',
    'mo tab nghe': 'tab_listen',
    'open listen tab': 'tab_listen',
    'mo tab hieu': 'tab_understand',
    'open understand tab': 'tab_understand',
    'mo tab nho': 'tab_remember',
    'open remember tab': 'tab_remember',
    'mo thu vien doc': 'read_library',
    'open read library': 'read_library',
    'mo thu vien nghe': 'listen_library',
    'open listen library': 'listen_library',
    'mo nhanh': 'mascot_palette',
    'quick open': 'mascot_palette',
    'phat nhac': 'playback_play',
    'play audio': 'playback_play',
    'tiep tuc phat': 'playback_play',
    'resume audio': 'playback_play',
    'tam dung': 'playback_pause',
    'pause audio': 'playback_pause',
    'bai tiep': 'playback_next',
    'next track': 'playback_next',
    'bai truoc': 'playback_previous',
    'previous track': 'playback_previous',
    'nhanh hon': 'playback_faster',
    'faster': 'playback_faster',
    'cham hon': 'playback_slower',
    'slower': 'playback_slower',
  };

  static MascotActionDef? direct(String input) {
    // Do not normalize away quoting/punctuation into an executable command.
    final trimmed = input.trim().replaceFirst(RegExp(r'[.!]$'), '');
    if (RegExp(r'''["'`\n;:?]''').hasMatch(trimmed)) return null;
    final folded = mascotFoldVietnameseAccents(trimmed);
    if (RegExp(r'[^a-z0-9 ]').hasMatch(folded)) return null;
    final id = commands[mascotNormalizeCommand(trimmed)];
    return id == null ? null : MascotIntentRegistry.byId(id);
  }

  /// LLM proposals outside the exact grammar require explicit confirmation.
  /// Never run a tool merely because the model mentioned its directive.
  static bool authorizes(String input, String actionId) =>
      direct(input)?.id == actionId;

  static bool supportsPlayback(String id) => const {
    'playback_play',
    'playback_pause',
    'playback_next',
    'playback_previous',
    'playback_faster',
    'playback_slower',
  }.contains(id);
}
