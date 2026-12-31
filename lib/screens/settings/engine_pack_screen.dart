// lib/screens/settings/engine_pack_screen.dart
//
// PLAN-065 §13 (Tier 2) + yêu cầu owner 2026-12-30: quản lý gói Document
// Engine ngay trong app — xem trạng thái đã cài, NHẬP TỪ FILE CỤC BỘ
// (.i4upack người dùng đã tải về máy) bên cạnh đường tải từ mạng sẽ đấu sau,
// và gỡ gói. Engine là thư viện native ~37MB nên cố ý không nằm sẵn trong
// bản dựng mặc định; vắng mặt = tính năng tài liệu nâng cao vắng mặt trong
// im lặng (DocumentEngineGate).
import 'package:file_picker/file_picker.dart';
import 'package:in4up/core/language/localized_material.dart';

import 'artefact_license_text.dart';
import '../../features/great_library/services/engine_pack_installer.dart';
import '../../features/great_library/services/engine_pack_wiring.dart';

/// Hiện giấy phép Artefact trong một dialog tự chứa với văn bản ĐẦY ĐỦ
/// (MIT + Apache-2.0 + NOTICE — xem artefact_license_text.dart), cuộn và
/// chọn/chép được. (Đi đường LicenseRegistry/showLicensePage từng dùng
/// LicenseWithAuthors — đã bị gỡ khỏi SDK 3.44, còn LicenseEntry thành
/// lớp trừu tượng không khởi tạo trực tiếp được; dialog tránh phụ thuộc
/// API hay đổi của SDK.)
Future<void> _showArtefactLicense(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Mã nguồn mở'),
      content: const SingleChildScrollView(
        child: SelectableText(
          kArtefactLicenseText,
          style: TextStyle(fontSize: 12, height: 1.45),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Đóng'),
        ),
      ],
    ),
  );
}

class EnginePackScreen extends StatefulWidget {
  const EnginePackScreen({super.key});

  @override
  State<EnginePackScreen> createState() => _EnginePackScreenState();
}

class _EnginePackScreenState extends State<EnginePackScreen> {
  EnginePackInstallerApi? _installer;
  InstalledEnginePack? _installed;
  bool _busy = false;
  String? _messageKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final installer = await createEnginePackInstaller();
    final installed = await installer.installed();
    if (!mounted) return;
    setState(() {
      _installer = installer;
      _installed = installed;
    });
  }

  Future<void> _importFromDevice() async {
    final installer = _installer;
    if (installer == null || _busy) return;
    FilePickerResult? picked;
    try {
      picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['i4upack'],
        dialogTitle: context.uiText('Nhập gói Document Engine'),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _messageKey = 'Không mở được trình chọn tệp');
      return;
    }
    final files = picked?.files;
    final file = (files != null && files.isNotEmpty) ? files.first : null;
    if (file == null) return; // Người dùng huỷ chọn — im lặng.

    setState(() {
      _busy = true;
      _messageKey = null;
    });
    try {
      final EnginePackImportResult result;
      if (file.path != null) {
        result = await installer.importFromPath(file.path!);
      } else if (file.bytes != null) {
        result = await installer.importFromBytes(file.bytes!);
      } else {
        result = EnginePackImportResult.failed(
            EnginePackImportFailure.ioError);
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _installed = result.installed ?? _installed;
        _messageKey = result.ok
            ? 'Đã cài Document Engine'
            : (result.failure?.messageKey ??
                EnginePackImportFailure.ioError.messageKey);
      });
    } finally {
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  Future<void> _uninstall() async {
    final installer = _installer;
    if (installer == null || _busy) return;
    setState(() {
      _busy = true;
      _messageKey = null;
    });
    final removed = await installer.uninstall();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (removed) {
        _installed = null;
        _messageKey = 'Đã gỡ Document Engine';
      } else {
        _messageKey = 'Không gỡ được gói đã cài';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final installed = _installed;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Document Engine'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_busy) const LinearProgressIndicator(),
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  leading: Icon(
                    installed == null
                        ? Icons.download_outlined
                        : Icons.check_circle_outline,
                  ),
                  title: Text(
                    installed == null
                        ? 'Chưa cài Document Engine'
                        : 'Đã cài Document Engine',
                  ),
                  subtitle: installed == null
                      ? const Text(
                          'Đọc PDF/Office nâng cao (docx, xlsx, pptx…) bằng gói engine riêng — không nằm sẵn trong app để giữ bản dựng nhẹ.')
                      : Text(
                          '${installed.engineVersion} · API ${installed.apiVersion} · ${installed.abi}'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _busy ? null : _importFromDevice,
                        icon: const Icon(Icons.folder_open_outlined),
                        label: const Text('Nhập gói từ thiết bị…'),
                      ),
                      if (installed != null)
                        TextButton(
                          onPressed: _busy ? null : _uninstall,
                          child: const Text('Gỡ cài đặt'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Cách lấy gói: tải file .i4upack của Document Engine về máy rồi nhập từ đây (hoặc — khi bản phát hành sẵn sàng — tải ngay trong app). Gói được kiểm tra toàn vẹn và đúng nền tảng trước khi cài.',
          ),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.folder_zip_outlined),
            title: const Text('Mã nguồn mở'),
            subtitle: const Text(
                'Artefact (MIT hoặc Apache-2.0) cùng các thư viện đi kèm trong engine'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showArtefactLicense(context),
          ),
          if (_messageKey != null) ...[
            const SizedBox(height: 12),
            Text(
              _messageKey!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
    );
  }
}
