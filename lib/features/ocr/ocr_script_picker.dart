import '../../core/language/localized_material.dart';
import 'ocr_script.dart';
import 'ocr_script_preferences.dart';

String ocrScriptLabel(OcrScript script) => switch (script) {
  OcrScript.latin => 'Latin (Việt, Anh, Pāḷi Roman)',
  OcrScript.chinese => 'Chữ Trung',
  OcrScript.devanagari => 'Chữ Devanagari',
};

class OcrScriptPicker extends StatelessWidget {
  const OcrScriptPicker({super.key, this.initial = OcrScript.latin});
  final OcrScript initial;

  static Future<OcrScript?> show(
    BuildContext context, {
    OcrScript? initial,
  }) async {
    final resolvedInitial = initial ?? await OcrScriptPreferences.readLastUsed();
    if (!context.mounted) return null;
    final selected = await showAppGlassModalSheet<OcrScript>(
      context: context,
      builder: (_) =>
          SafeArea(top: false, child: OcrScriptPicker(initial: resolvedInitial)),
    );
    if (selected != null) await OcrScriptPreferences.remember(selected);
    return selected;
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          context.uiText('Hệ chữ OCR'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      for (final script in OcrScript.values)
        ListTile(
          title: Text(context.uiText(ocrScriptLabel(script))),
          trailing: script == initial ? const Icon(Icons.check) : null,
          onTap: () => Navigator.of(context).pop(script),
        ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.uiText('Hủy')),
      ),
    ],
  );
}

class OcrScriptField extends StatelessWidget {
  const OcrScriptField({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final OcrScript value;
  final ValueChanged<OcrScript> onChanged;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(context.uiText('Hệ chữ OCR')),
    subtitle: Text(context.uiText(ocrScriptLabel(value))),
    trailing: const Icon(Icons.expand_more),
    onTap: () async {
      final script = await OcrScriptPicker.show(context, initial: value);
      if (script != null && context.mounted) onChanged(script);
    },
  );
}
