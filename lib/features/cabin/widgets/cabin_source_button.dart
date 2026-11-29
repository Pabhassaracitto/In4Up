import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/models/cabin_source_anchor.dart';

import '../screens/cabin_session_review_screen.dart';
import '../models/cabin_session.dart';
import '../models/cabin_text_focus.dart';
import '../services/cabin_study_bridge.dart';

class CabinSourceButton extends StatefulWidget {
  const CabinSourceButton({super.key, required this.source, required this.beforeOpen, this.resolve, this.textFocus});
  final CabinSourceAnchor source;
  final CabinTextFocus? textFocus;
  final Future<CabinSession?> Function(CabinSourceAnchor)? resolve;
  final Future<void> Function() beforeOpen;

  @override
  State<CabinSourceButton> createState() => _CabinSourceButtonState();
}

class _CabinSourceButtonState extends State<CabinSourceButton> {
  bool _busy = false;

  Future<void> _open() async {
    setState(() => _busy = true);
    try {
      await widget.beforeOpen();
      final session = await (widget.resolve ?? const CabinStudyBridge().resolve)(widget.source);
      if (!mounted) return;
      if (session == null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.uiText(
            'Không tìm thấy câu nguồn trên thiết bị này. Bản sao ôn tập vẫn được giữ.'))));
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
          CabinSessionReviewScreen(session: session, focusSource: widget.source,
              focusText: widget.textFocus)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: _busy ? null : _open,
    tooltip: context.uiText('Về câu nguồn Cabin'),
    icon: const Icon(Icons.my_location_outlined),
  );
}
