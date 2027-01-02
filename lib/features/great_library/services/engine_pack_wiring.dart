// lib/features/great_library/services/engine_pack_wiring.dart
//
// PLAN-065 §13 — điểm cắm tạo EnginePackInstaller theo nền tảng (conditional
// import như great_library_wiring.dart): native dùng io thật trên đĩa, web
// dùng stub báo unsupported.

import 'engine_pack_installer_stub.dart'
    if (dart.library.io) 'engine_pack_installer_io.dart' as impl;

import 'engine_pack_installer.dart';

/// Tạo installer cho nền tảng hiện tại (native: đĩa thật; web: stub).
Future<EnginePackInstallerApi> createEnginePackInstaller() =>
    impl.createEnginePackInstaller();
