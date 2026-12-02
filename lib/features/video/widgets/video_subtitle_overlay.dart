import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';

/// User content only: never run original or translated text through UI i18n.
class VideoSubtitleOverlay extends StatelessWidget {
  const VideoSubtitleOverlay({super.key, required this.text, this.translation});

  final String text;
  final String? translation;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          material.Text(
            text,
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
          if (translation != null) ...[
            const SizedBox(height: 4),
            material.Text(
              translation!,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 16, height: 1.3),
            ),
          ],
        ],
      ),
    );
  }
}
