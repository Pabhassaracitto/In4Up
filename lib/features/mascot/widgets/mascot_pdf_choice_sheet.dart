import '../../../core/language/localized_material.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../screens/read_mode/models/recent_file.dart';

/// Titles and paths are source content: do not run them through the UI shim.
class MascotPdfChoiceSheet extends StatelessWidget {
  const MascotPdfChoiceSheet({
    super.key,
    required this.candidates,
    required this.onSelected,
    required this.onCancel,
  });
  final List<RecentFile> candidates;
  final ValueChanged<RecentFile> onSelected;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.6,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.uiText('Chọn PDF để mở'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: onCancel,
                child: Text(context.uiText('Hủy')),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: candidates.length,
            itemBuilder: (context, index) {
              final file = candidates[index];
              return ListTile(
                title: RichText(
                  text: TextSpan(
                    text: file.title,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: RichText(
                  text: TextSpan(
                    text: file.localPath ?? file.id,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => onSelected(file),
              );
            },
          ),
        ),
      ],
    ),
  );
}
