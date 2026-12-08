import 'package:flutter/material.dart' hide Text;
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/features/tipitaka/services/dpd_dictionary_service.dart';

/// Contextual DPD lookup and optional local database management for the reader.
class DpdWordLookupSheet extends StatefulWidget {
  const DpdWordLookupSheet({super.key, required this.query});

  final String query;

  @override
  State<DpdWordLookupSheet> createState() => _DpdWordLookupSheetState();
}

class _DpdWordLookupSheetState extends State<DpdWordLookupSheet> {
  final DpdDictionaryService _service = DpdDictionaryService.instance;
  bool _loading = true;
  bool _installed = false;
  bool _installing = false;
  String? _installedVersion;
  String? _error;
  String _progressMessage = '';
  double _progress = 0;
  List<DpdDictionaryEntry> _entries = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final installed = await _service.isInstalled();
      final version = installed ? await _service.installedVersion() : null;
      final entries = installed ? await _service.lookup(widget.query) : const <DpdDictionaryEntry>[];
      if (!mounted) return;
      setState(() {
        _installed = installed;
        _installedVersion = version;
        _entries = entries;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _install() async {
    if (_installing) return;
    setState(() {
      _installing = true;
      _error = null;
      _progress = 0;
      _progressMessage = 'Preparing download…';
    });
    try {
      await _service.install(onProgress: (progress, message) {
        if (!mounted) return;
        setState(() {
          _progress = progress;
          _progressMessage = message;
        });
      });
      if (!mounted) return;
      setState(() => _installing = false);
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _installing = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _uninstall() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.uiText('Remove the Pāḷi dictionary?')),
        content: Text(context.uiText(
          'The downloaded DPD database will be deleted from this device. The Tipiṭaka text will stay available.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.uiText('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.uiText('Remove')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.uninstall();
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * .78;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: height),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.uiText('Pāḷi dictionary'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: context.uiText('Close'),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    widget.query,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontStyle: FontStyle.italic,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.uiText('Digital Pāḷi Dictionary by Bodhirasa Bhikkhu · CC BY-NC-SA 4.0. Attribution, non-commercial and share-alike terms apply.'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  if (_installing) ...[
                    LinearProgressIndicator(value: _progress == 0 ? null : _progress),
                    const SizedBox(height: 8),
                    Text(context.uiText(_progressMessage)),
                  ] else if (!_installed) ...[
                    Text(context.uiText(
                      'Get offline Pāḷi lookup with the Digital Pāḷi Dictionary. Nothing downloads until you choose to install it.',
                    )),
                    const SizedBox(height: 10),
                    Text(context.uiText(
                      'Download: about 196 MiB. Allow about 1.3 GB free for a first install; the installed database is about 1.1 GB. Updates need extra temporary space.',
                    )),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _installing ? null : _install,
                      icon: const Icon(Icons.download),
                      label: Text(context.uiText('Download and install DPD')),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(context.uiText(
                            'Installed version: ${_installedVersion ?? 'unknown'}',
                          )),
                        ),
                        IconButton(
                          tooltip: context.uiText('Remove dictionary'),
                          onPressed: _uninstall,
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                    if (_installedVersion?.replaceFirst(RegExp(r'^v'), '') !=
                        DpdDictionaryService.releaseVersion.replaceFirst('v', ''))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _install,
                          icon: const Icon(Icons.system_update_alt),
                          label: Text(context.uiText('Install current DPD release')),
                        ),
                      ),
                    if (_entries.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(context.uiText(
                          'No exact DPD entry found. Try another Pāḷi form.',
                        )),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: _entries.length,
                          separatorBuilder: (_, __) => const Divider(height: 20),
                          itemBuilder: (context, index) {
                            final entry = _entries[index];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  [entry.lemma, entry.partOfSpeech]
                                      .where((part) => part.isNotEmpty)
                                      .join(' · '),
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(entry.meaning),
                              ],
                            );
                          },
                        ),
                      ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!, style: Theme.of(context).textTheme.bodySmall),
                    if (!_installed)
                      TextButton(
                        onPressed: _install,
                        child: Text(context.uiText('Try again')),
                      ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    context.uiText('Dictionary data stays on this device; lookup works offline after installation.'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
      ),
    );
  }
}
