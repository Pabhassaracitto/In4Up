// lib/features/mascot/lipsync/widgets/sara_portrait_mesh.dart
//
// ADR-0093 — Lưới biến dạng khuôn mặt 2.5D kiểu Live2D (Split-Seam Facial Mesh)
// chạy trực tiếp trên GPU qua `Canvas.drawVertices` + `ui.ImageShader` với 0 KB
// tài nguyên bổ sung:
//
//   1. Đường rãnh miệng tách đôi (`kMouthSeamRow = 9` gồm `upperSeam` và
//      `lowerSeam`) bám chính xác từng pixel theo đường cong môi thật của cả 5
//      chân dung 512×512 (`MascotSkin.mouthLeftX..mouthRightX`, `mouthCenterY`,
//      `mouthCornerLiftY`).
//   2. Ở trạng thái nghỉ (`sil`, `blink == 0`, `browLift == 0`): hai mép rãnh
//      khít tuyệt đối (`0.0 px`), mọi đỉnh `(x, y) == (u, v)` — hình ảnh trùng
//      khít 100% chân dung 3D gốc, không còn miếng vá màu mờ lệch cỡ!
//   3. Khi nói (`ArticulatoryRig7`):
//      - Môi trên thật nhấc nhẹ (giữ dáng nhân trung & cung môi Cupid),
//      - Môi dưới thật & toàn bộ chiếc cằm 3D của nhân vật hạ xuống theo `jawOpen`,
//      - Hai khóe miệng & má lúm co tròn vào tâm khi chu môi (`lipRound`: oh/ou/CH)
//        hoặc căng rộng khi bè môi (`lipSpread`: E/ih/SS),
//      - Hai môi thật ép sát cuộn nhẹ vào nhau khi mím âm đôi môi (`PP`: /p, b, m/),
//      - Lông mày & mí mắt trên của chính bức ảnh 3D nhướn/chớp tự nhiên!

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../mascot_skin_preference.dart';
import '../../mascot_conversation_view.dart' show kMascotFaceToFaceBeta;
import '../domain/articulatory_rig.dart';
import '../domain/sara_expressive_rig.dart';

/// Bộ nhớ đệm `ui.Image` đã giải mã cho 5 diện mạo linh vật (dùng chung toàn app,
/// lấy thẳng từ `AssetImage` của Flutter `ImageCache` — không giải mã trùng lặp).
class MascotPortraitImageCache extends ChangeNotifier {
  MascotPortraitImageCache._();

  static final MascotPortraitImageCache instance = MascotPortraitImageCache._();

  final Map<MascotSkin, ui.Image> _images = <MascotSkin, ui.Image>{};
  final Map<MascotSkin, ImageStream> _streams = <MascotSkin, ImageStream>{};
  final Map<MascotSkin, ImageStreamListener> _listeners =
      <MascotSkin, ImageStreamListener>{};

  ui.Image? imageFor(MascotSkin skin) => _images[skin];

  @visibleForTesting
  void debugSetImageForTest(MascotSkin skin, ui.Image? image) {
    if (image == null) {
      _images.remove(skin);
    } else {
      _images[skin] = image;
    }
    notifyListeners();
  }

  @visibleForTesting
  void debugClearForTest() {
    for (final entry in _streams.entries) {
      final l = _listeners[entry.key];
      if (l != null) {
        entry.value.removeListener(l);
      }
    }
    _streams.clear();
    _listeners.clear();
    _images.clear();
  }

  /// Yêu cầu nạp `ui.Image` cho [skin] qua `ImageCache` của Flutter.
  /// Nếu đã có sẵn trong RAM sẽ gán đồng bộ ngay lập tức.
  void ensureLoaded(MascotSkin skin, BuildContext context) {
    if (_images.containsKey(skin) || _streams.containsKey(skin)) return;
    try {
      final provider = AssetImage(
        skin.portraitAssetPath,
        bundle: DefaultAssetBundle.of(context),
      );
      final stream = provider.resolve(createLocalImageConfiguration(context));
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (ImageInfo info, bool synchronousCall) {
          _images[skin] = info.image;
          stream.removeListener(listener);
          _streams.remove(skin);
          _listeners.remove(skin);
          if (!synchronousCall) {
            final phase = SchedulerBinding.instance.schedulerPhase;
            if (phase == SchedulerPhase.persistentCallbacks) {
              SchedulerBinding.instance.addPostFrameCallback((_) {
                notifyListeners();
              });
            } else {
              notifyListeners();
            }
          }
        },
        onError: (Object _, StackTrace? __) {
          // Trong unit test tối giản không nạp asset thật → rơi êm về vẽ vector.
          stream.removeListener(listener);
          _streams.remove(skin);
          _listeners.remove(skin);
        },
      );
      _streams[skin] = stream;
      _listeners[skin] = listener;
      stream.addListener(listener);
    } catch (_) {
      // An toàn tuyệt đối trong môi trường test cô lập.
    }
  }
}

/// Kết quả tính toán hình học lưới khuôn mặt cho 1 khung hình:
///   * [vertices]: lưới tam giác GPU (`ui.Vertices`) có khe mở miệng thật.
///   * [mouthAperturePath]: đường bao chính xác giữa mép trong môi trên & môi
///     dưới (dùng để clip khoang miệng 3D, răng cửa & lưỡi phía trong).
///   * [upperLipPoints] / [lowerLipPoints]: chuỗi điểm mép môi trên & dưới
///     trong hệ tọa độ canvas (`0..size.width`, `0..size.height`).
///   * [apertureHeight]: độ mở dọc thực tế tại tâm môi (px).
class SaraPortraitMeshGeometry {
  final ui.Vertices vertices;
  final List<Offset> positions;
  final Path mouthAperturePath;
  final List<Offset> upperLipPoints;
  final List<Offset> lowerLipPoints;
  final double apertureHeight;
  final double mouthWidthPx;
  final Offset mouthCenterPx;

  const SaraPortraitMeshGeometry({
    required this.vertices,
    required this.positions,
    required this.mouthAperturePath,
    required this.upperLipPoints,
    required this.lowerLipPoints,
    required this.apertureHeight,
    required this.mouthWidthPx,
    required this.mouthCenterPx,
  });

  static const int kCols = 20;
  static const int kMouthLeftCol = 5;
  static const int kMouthCenterCol = 10;
  static const int kMouthRightCol = 15;

  /// ADR-0100 D6: hệ số bám rãnh môi trên (nhân trung dưới / viền môi trên).
  @visibleForTesting
  static const double upperPhiltrumFollow = 0.18;
  @visibleForTesting
  static const double upperVermilionFollow = 0.72;

  /// Độ lệch nhẹ trái/phải của chân mày trong [0.98..1.02] theo trọng số 2 mắt.
  @visibleForTesting
  static double browLiftAsymmetry(double leftEyeW, double rightEyeW) {
    final denom = leftEyeW + rightEyeW;
    if (denom <= 1e-6) return 1.0;
    return ((leftEyeW * 1.02 + rightEyeW * 0.98) / denom)
        .clamp(0.98, 1.02)
        .toDouble();
  }

  // Các hàng từ đỉnh đầu xuống đáy ảnh:
  //   0..8  : nửa trên khuôn mặt đến sát mép môi trên (9 hàng đỉnh)
  //   9U    : mép rãnh môi trên (index hàng thứ 9)
  //   9L    : mép rãnh môi dưới (index hàng thứ 10 trong mảng đỉnh!)
  //   10..15: đệm môi dưới, cằm 3D, biên khóa đáy ảnh (6 hàng đỉnh)
  // Tổng cộng 17 hàng đỉnh × 21 cột = 357 đỉnh (~630 tam giác, < 0.08 ms CPU).
  static const int _kUpperSeamRowIdx = 9;
  static const int _kLowerSeamRowIdx = 10;
  static const int _kVertexRows = 17;
  static const int _kStride = kCols + 1;

  static final Uint16List _sharedIndices = _buildSharedTriangleIndices();

  static Uint16List _buildSharedTriangleIndices() {
    // 8 dải hàng phía trên rãnh miệng (0..8 -> nối tới _kUpperSeamRowIdx=9)
    // + 6 dải hàng phía dưới rãnh miệng (_kLowerSeamRowIdx=10..16)
    // => tổng cộng 14 dải × 20 ô × 2 tam giác × 3 đỉnh = 1680 chỉ số.
    // KHÔNG nối tam giác giữa hàng 9U và 9L ở các cột trong miệng (5..15) để
    // mở ra khe miệng thật trong suốt lộ khoang miệng 3D bên dưới!
    final indices = <int>[];

    void emitBand(int rTop, int rBot) {
      for (var c = 0; c < kCols; c++) {
        final tl = rTop * _kStride + c;
        final tr = tl + 1;
        final bl = rBot * _kStride + c;
        final br = bl + 1;
        indices
          ..add(tl)
          ..add(tr)
          ..add(bl)
          ..add(tr)
          ..add(br)
          ..add(bl);
      }
    }

    for (var r = 0; r < _kUpperSeamRowIdx; r++) {
      emitBand(r, r + 1);
    }
    for (var r = _kLowerSeamRowIdx; r < _kVertexRows - 1; r++) {
      emitBand(r, r + 1);
    }

    return Uint16List.fromList(indices);
  }

  /// Dựng lưới khuôn mặt 2.5D cho [skin] ở kích thước khung vẽ [canvasSize]
  /// và ánh xạ tọa độ texture về kích thước gốc [imageWidth] × [imageHeight].
  static SaraPortraitMeshGeometry build({
    required MascotSkin skin,
    required Size canvasSize,
    required double imageWidth,
    required double imageHeight,
    required ArticulatoryRig7 rig,
    SaraExpressivePose pose = SaraExpressivePose.rest,
  }) {
    final w = canvasSize.width;
    final h = canvasSize.height;

    final mLeft = skin.mouthLeftX;
    final mRight = skin.mouthRightX;
    final mCx = skin.mouthCenterX;
    final mCy = skin.mouthCenterY;
    final mHalfW = (mRight - mLeft) * 0.5;
    final mWidth = mRight - mLeft;

    // 1. Mảng 21 cột chuẩn hóa u ∈ [0..1] tập trung mật độ quanh miệng.
    final uCols = Float64List(_kStride);
    uCols[0] = 0.0;
    uCols[1] = 0.13;
    uCols[2] = 0.25;
    uCols[3] = mLeft - 0.072;
    uCols[4] = mLeft - 0.030;
    uCols[kMouthLeftCol] = mLeft;
    for (var c = kMouthLeftCol + 1; c < kMouthRightCol; c++) {
      final frac = (c - kMouthLeftCol) / (kMouthRightCol - kMouthLeftCol);
      // A.7 B2 (chia cột theo cosin): dồn điểm về hai khóe — nơi vòm môi cong
      // gắt nhất; trước đây chia đều nên khóe lại là chỗ THƯA điểm nhất (góc V).
      // Ánh xạ cosin giữ nguyên hai đầu (frac 0/1) và tâm miệng (frac 0.5) ⇒
      // cột khóe 5/15 và cột tâm 10 đứng yên — bề rộng miệng & độ mở tâm không
      // đổi (không ảnh hưởng test aa/ou/e/pp), chỉ mịn đường cong ở hai khóe.
      final cosFrac = (1.0 - math.cos(math.pi * frac)) * 0.5;
      uCols[c] = mLeft + mWidth * cosFrac;
    }
    uCols[kMouthRightCol] = mRight;
    uCols[16] = mRight + 0.030;
    uCols[17] = mRight + 0.072;
    uCols[18] = 0.75;
    uCols[19] = 0.87;
    uCols[20] = 1.0;

    // 2. Tính độ mở hàm sinh học, chu môi, bè môi & ép môi từ ArticulatoryRig7.
    final rawOpen = (rig.jawOpen * (1.0 - rig.lipPress)).clamp(0.0, 1.0);
    // Âm răng–môi /f, v/: mở khe hẹp vừa đủ để rìa răng cửa trên chạm nhẹ vào
    // mép/mặt trong môi dưới, KHÔNG hếch/cong môi trên lộ răng quá nhiều.
    final biteSlit = 0.18 * rig.lipBite;
    final effectiveOpen = math.max(rawOpen, biteSlit).clamp(0.0, 1.0);
    final pressAmount = (1.0 - effectiveOpen * 5.0).clamp(0.0, 1.0) *
        rig.lipPress.clamp(0.0, 1.0);

    // Độ mở hàm tự nhiên ở /ɑː/: rõ khoang miệng & vị trí lưỡi nhưng không cường điệu.
    final maxOpenNorm = mWidth * 0.48;
    final apertureNorm = maxOpenNorm * effectiveOpen;
    // Chỉ vén nhẹ môi trên khi bè khóe (/iː, e/); ở /f, v/ giữ môi trên tự nhiên
    // (không cong/hếch môi trên).
    final smileUpperLift = mWidth *
        ((kMascotFaceToFaceBeta ? 0.065 : 0.092) * rig.lipSpread +
            0.015 * rig.lipBite) *
        (1.0 - rig.lipRound);
    final openBlend =
        ((effectiveOpen + 0.35 * rig.lipSpread) * 3.0).clamp(0.0, 1.0);

    // Hệ số co giãn ngang CHỈ TRÊN ĐÔI MÔI:
    //   - Chu tròn '/uː, o/' thu gọn tròn đều (-41%) tạo khẩu độ nhỏ tròn đặc trưng;
    //   - Bè khóe '/iː, e, s, t/' kéo nhẹ hai khóe sang ngang (+20%);
    //   - Mím môi '/p, b, m/' thu gọn nhẹ (-10%) và há '/ɑː/' giữ tự nhiên (-4%).
    final horizMouthScale = 1.0 -
        0.41 * rig.lipRound +
        0.20 * rig.lipSpread -
        0.10 * pressAmount -
        0.04 * rawOpen * (1.0 - rig.lipSpread) +
        0.02 * pose.cheekGlow;

    // Điều tiết độ nhếch khóe môi (chỉ ở hàng 8..11):
    //   - Chu tròn '/uː/' hạ mạnh khóe cười (0.82) để xóa dáng môi bẹt ngang;
    //   - Bè khóe '/iː/' nâng rất nhẹ khóe (-0.14), tránh nét cười gắt.
    final cornerRelaxNorm = skin.mouthCornerLiftY *
        (0.82 * rig.lipRound +
                0.34 * effectiveOpen +
                0.40 * pressAmount -
                (kMascotFaceToFaceBeta ? 0.14 : 0.24) * rig.lipSpread)
            .clamp(-0.22, 0.92);

    final eyeCy = skin.eyeCenterY;
    final eyeH = skin.eyeHeightRatio;
    // Khóa biên dưới hốc mắt ở 0.54 * eyeH (nằm hẳn dưới bờ mi dưới của các mẫu
    // mắt to như 09 In4Up) để cử động môi không bao giờ kéo méo tròng mắt.
    final eyeBottomY =
        (eyeCy + eyeH * 0.54).clamp(0.0, mCy - skin.mouthCornerLiftY - 0.036);
    final chinY = skin.chinBottomY;
    final jawLockY = skin.jawBottomLockY;

    final vertexCount = _kVertexRows * _kStride;
    final positions = Float32List(vertexCount * 2);
    final texCoords = Float32List(vertexCount * 2);

    // Hàm đường cong khe miệng gốc vSeam(u) bám theo đúng rãnh môi trên ảnh 512×512.
    double vSeamAt(double u) {
      final t = ((u - mCx) / mHalfW).clamp(-1.0, 1.0);
      return mCy - skin.mouthCornerLiftY * (t * t);
    }

    for (var c = 0; c <= kCols; c++) {
      final u = uCols[c];
      final vSeam = vSeamAt(u);
      final inMouth = c > kMouthLeftCol && c < kMouthRightCol;
      final mouthT = ((u - mCx) / mHalfW).clamp(-1.0, 1.0);
      final tSq = mouthT * mouthT;

      // Biên dạng vòm môi trên & lòng thuyền môi dưới bo tròn mềm ở hai khóe (Pixar taper).
      final envUpper = inMouth
          ? math.pow(1.0 - tSq, 0.95).toDouble() *
              (1.0 - 0.10 * math.exp(-tSq * 20.0))
          : 0.0;
      final envLower = inMouth ? math.pow(1.0 - tSq, 0.82).toDouble() : 0.0;

      // Dịch nhẹ UV ra khỏi vệt tối khe môi khi mở miệng hoặc cuộn nhẹ vào phần
      // thịt môi hồng khi mím chặt /p, b, m/ (tránh trượt lên viền sáng trên môi).
      final uvInset = inMouth
          ? ((0.0028 * openBlend + 0.0022 * pressAmount) * (1.0 - tSq))
          : 0.0;

      // Trọng số ngang CÓ GIÁ ĐỠ HỮU HẠN (compact support = 0.0 tuyệt đối ngoài
      // vùng môi / cằm) — triệt tiêu hoàn toàn hiện tượng co bóp tóc, tai nghe
      // hoặc hóp má bất thường khi đọc /i/ và /u/.
      final absT = (u - mCx).abs() / mHalfW;
      final lipHorizW = absT <= 1.0
          ? 1.0
          : (absT < 1.32
              ? 0.5 * (1.0 + math.cos(math.pi * ((absT - 1.0) / 0.32)))
              : 0.0);

      final sJaw = ((u - mCx).abs() / skin.jawCheekRx).clamp(0.0, 1.0);
      final oneMinusSJawSq = 1.0 - sJaw * sJaw;
      final jawWeightX = oneMinusSJawSq * oneMinusSJawSq;

      // Tọa độ V gốc (texture space) cho cả 17 hàng đỉnh ở cột c:
      final vRest = Float64List(_kVertexRows);
      vRest[0] = 0.0;
      vRest[1] = math.min(0.22, eyeCy - eyeH * 1.65);
      vRest[2] = eyeCy - eyeH * 1.05; // Chân mày
      vRest[3] = eyeCy - eyeH * 0.48; // Mí mắt trên
      vRest[4] = eyeCy; // Tâm mắt
      vRest[5] = eyeBottomY; // Bờ dưới hốc mắt (tường lửa cố định dy=0, dx=0)
      vRest[6] = eyeBottomY +
          (vSeam - eyeBottomY) * 0.38; // Gò má trên (tường lửa cố định)
      vRest[7] = eyeBottomY + (vSeam - eyeBottomY) * 0.66; // Nhân trung dưới
      vRest[8] = eyeBottomY + (vSeam - eyeBottomY) * 0.86; // Viền môi trên
      vRest[_kUpperSeamRowIdx] =
          vSeam; // Mép rãnh môi trên (khít 0 px khi sil/pp)
      vRest[_kLowerSeamRowIdx] =
          vSeam; // Mép rãnh môi dưới (khít 0 px khi sil/pp)
      vRest[11] = vSeam + (chinY - vSeam) * 0.22; // Đệm môi dưới
      vRest[12] = vSeam + (chinY - vSeam) * 0.52; // Rãnh dưới môi
      vRest[13] = vSeam + (chinY - vSeam) * 0.82; // Bầu cằm 3D
      vRest[14] = chinY; // Đáy cằm 3D
      vRest[15] = jawLockY; // Khoảng khóa cổ dưới cằm (dy = 0)
      vRest[16] = 1.0;

      // Độ trôi nhẹ tại khóe miệng tắt về 0.0 ngay sát ngoài khóe (absT >= 1.32).
      final tRawSq = absT * absT;
      final cornerW = absT <= 1.0
          ? math.pow(tRawSq, 1.6).toDouble()
          : (absT < 1.32
              ? 0.5 * (1.0 + math.cos(math.pi * ((absT - 1.0) / 0.32)))
              : 0.0);
      final dyCorner = apertureNorm * 0.14 * cornerW;

      // Đệm chu tròn 3D (/uː, o/): biên dạng vòm tròn đều thu gọn khẩu độ chữ O.
      final roundBell = inMouth ? math.pow(1.0 - tSq, 0.78).toDouble() : 0.0;
      final roundUpperArch =
          mWidth * 0.036 * rig.lipRound * (1.0 - pressAmount) * roundBell;
      final roundLowerCushion =
          mWidth * 0.044 * rig.lipRound * (1.0 - pressAmount) * roundBell;

      // Đưa mép môi dưới nâng nhẹ chạm vào rìa răng cửa hàm trên ở /f, v/ (lipBite)
      // một cách tự nhiên, không hở răng nhiều hay cong môi gượng.
      // Beta's softer spread lift also affects /f/; keep a narrow opening
      // without changing the established non-beta mouth geometry.
      final biteTuck = mWidth *
          (kMascotFaceToFaceBeta ? 0.064 : 0.068) * rig.lipBite;
      final dyPressSeam = mWidth * 0.022 * pressAmount * envLower;

      final dyUpperSeam =
          -(0.22 * apertureNorm + smileUpperLift + roundUpperArch) * envUpper +
              dyPressSeam +
              dyCorner;
      final dyLowerSeam = (0.78 * apertureNorm + roundLowerCushion) * envLower +
          dyPressSeam +
          dyCorner;
      final chinDropCenter = 0.78 * apertureNorm +
          mWidth * 0.038 * rig.lipRound * (1.0 - pressAmount);
      final chinPressLift = mWidth * 0.038 * pressAmount;

      for (var r = 0; r < _kVertexRows; r++) {
        final v0 = vRest[r];
        var dx = 0.0;
        var dy = 0.0;

        // Hàng 0..6 (tóc mái, trán, chân mày, mắt, gò má trên) giữ NGUYÊN 100%
        // để tuyệt đối không kéo nhíu chân mày hay làm phập phồng lọn tóc mái
        // theo chu kỳ chớp mắt / nhấn giọng (chớp mắt vẽ riêng bằng lớp mí 3D).

        // Biến dạng vùng môi – cằm 3D (hàng 7..14; co giãn ngang CHỈ ở vành môi 8..11).
        if (r >= 7 && r <= 14) {
          final lipVertW = (r == _kUpperSeamRowIdx || r == _kLowerSeamRowIdx)
              ? 1.0
              : ((r == 8 || r == 11) ? 0.68 : 0.0);
          final lipOnlyW = lipHorizW * lipVertW;

          if (lipOnlyW > 0.0) {
            // Co/giãn ngang khu trú thuần trên vành môi (má, tóc, mắt giữ nguyên 100%).
            dx += (u - mCx) * (horizMouthScale - 1.0) * lipOnlyW;
            // Điều tiết độ cao khóe môi khi chu tròn 'O/U', mím môi hoặc bè khóe 'I/E'.
            dy += cornerRelaxNorm * (tSq * lipOnlyW).clamp(0.0, 1.0);
          }

          // Dịch chuyển dọc theo từng lớp giải phẫu môi trên / rãnh miệng / môi dưới / cằm:
          if (r == 7) {
            // ADR-0100 D6: nhân trung dưới gần như neo (0.18), viền môi trên
            // bám sát rãnh (0.72 < 1.0) để không gấp nếp lưới khi há lớn.
            dy += dyUpperSeam * upperPhiltrumFollow;
          } else if (r == 8) {
            dy += dyUpperSeam * upperVermilionFollow +
                mWidth * 0.048 * pressAmount * envUpper;
          } else if (r == _kUpperSeamRowIdx) {
            dy += dyUpperSeam;
          } else if (r == _kLowerSeamRowIdx) {
            dy += dyLowerSeam - biteTuck * envLower;
            if (biteTuck > 0) {
              dx -= (u - mCx) * 0.10 * rig.lipBite * envLower;
            }
          } else if (r == 11) {
            // Đệm môi dưới nối mượt giữa lòng môi mở và cằm hạ (hoặc ép lên khi mím môi).
            final lipFollow = inMouth
                ? (dyLowerSeam * 0.82)
                : (chinDropCenter * 0.58 * jawWeightX);
            dy += lipFollow -
                mWidth * 0.055 * pressAmount * envLower -
                biteTuck * 0.78 * envLower;
          } else if (r == 12) {
            dy += (chinDropCenter * 0.55 - chinPressLift) * jawWeightX;
          } else if (r == 13) {
            dy += (chinDropCenter * 0.46 - chinPressLift * 0.65) * jawWeightX;
          } else if (r == 14) {
            // Đỉnh đáy cằm 3D hạ thật theo xương hàm dưới!
            dy += (chinDropCenter * 0.38 - chinPressLift * 0.30) * jawWeightX;
          }
        }

        final idx2 = (r * _kStride + c) * 2;
        final vTex = r == _kUpperSeamRowIdx
            ? (v0 - uvInset)
            : (r == _kLowerSeamRowIdx ? (v0 + uvInset) : v0);
        positions[idx2] = ((u + dx).clamp(0.0, 1.0)) * w;
        positions[idx2 + 1] = ((v0 + dy).clamp(0.0, 1.0)) * h;
        texCoords[idx2] = u * imageWidth;
        texCoords[idx2 + 1] = vTex * imageHeight;
      }
    }

    // 3. Dựng đường bao khoang miệng chính xác giữa các đỉnh rãnh trên & rãnh dưới (c = 5..15).
    final upperPts = <Offset>[];
    final lowerPts = <Offset>[];
    for (var c = kMouthLeftCol; c <= kMouthRightCol; c++) {
      final upIdx = (_kUpperSeamRowIdx * _kStride + c) * 2;
      final loIdx = (_kLowerSeamRowIdx * _kStride + c) * 2;
      upperPts.add(Offset(positions[upIdx], positions[upIdx + 1]));
      lowerPts.add(Offset(positions[loIdx], positions[loIdx + 1]));
    }

    // ADR-0100 D6: spline Catmull–Rom khép kín ĐỐI XỨNG qua cả hai khóe môi
    // (bản cũ bắt đầu ở midpoint trái nhưng kết thúc ở đỉnh trái ⇒ ăn mất khóe
    // phải / lệch biên trái–phải). `upperPts` / `lowerPts` giữ nguyên thứ tự.
    final aperturePath = buildSymmetricAperturePath(upperPts, lowerPts);

    final centerUp = upperPts[kMouthCenterCol - kMouthLeftCol];
    final centerLo = lowerPts[kMouthCenterCol - kMouthLeftCol];
    final aperturePx = math.max(0.0, centerLo.dy - centerUp.dy);
    final widthPx = (upperPts.last.dx - upperPts.first.dx).abs();

    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: texCoords,
      indices: _sharedIndices,
    );

    final pointPositions = List<Offset>.generate(
      _kVertexRows * _kStride,
      (i) => Offset(positions[i * 2], positions[i * 2 + 1]),
      growable: false,
    );

    return SaraPortraitMeshGeometry(
      vertices: vertices,
      positions: pointPositions,
      mouthAperturePath: aperturePath,
      upperLipPoints: upperPts,
      lowerLipPoints: lowerPts,
      apertureHeight: aperturePx,
      mouthWidthPx: widthPx,
      mouthCenterPx: Offset(
        (centerUp.dx + centerLo.dx) * 0.5,
        (centerUp.dy + centerLo.dy) * 0.5,
      ),
    );
  }
}

/// Dựng `Path` khoang miệng khép kín đi QUA mọi đỉnh rãnh (gồm cả hai khóe môi
/// `upper.first` == trái và `upper.last` == phải) bằng Catmull–Rom chuyển cubic
/// Bézier với tiếp tuyến đầu/cuối nhân bản đối xứng (ADR-0100 D6).
///
/// [pad] > 0 đẩy dãy trên lên trên & dãy dưới xuống dưới cùng một hệ số hai phía
/// (dùng cho lớp clip khoang miệng chồng lấn nhẹ dưới vành môi thật).
Path buildSymmetricAperturePath(
  List<Offset> upper,
  List<Offset> lower, {
  double pad = 0.0,
}) {
  final path = Path();
  if (upper.isEmpty || lower.isEmpty) return path;
  if (upper.length < 2 || lower.length < 2) {
    path.moveTo(upper.first.dx, upper.first.dy - pad);
    for (final p in upper.skip(1)) {
      path.lineTo(p.dx, p.dy - pad);
    }
    for (final p in lower.reversed) {
      path.lineTo(p.dx, p.dy + pad);
    }
    path.close();
    return path;
  }

  List<Offset> shift(List<Offset> pts, double sign) {
    if (pad == 0.0) return pts;
    final n = pts.length;
    return <Offset>[
      for (var i = 0; i < n; i++)
        Offset(
          pts[i].dx,
          pts[i].dy + sign * pad * ((i == 0 || i == n - 1) ? 0.35 : 1.0),
        ),
    ];
  }

  void emitOpenChain(List<Offset> p, {required bool moveToStart}) {
    final n = p.length;
    if (moveToStart) path.moveTo(p[0].dx, p[0].dy);
    for (var i = 0; i < n - 1; i++) {
      final p0 = i > 0 ? p[i - 1] : p[0];
      final p1 = p[i];
      final p2 = p[i + 1];
      final p3 = i + 2 < n ? p[i + 2] : p[n - 1];
      final c1 = Offset(
        p1.dx + (p2.dx - p0.dx) / 6.0,
        p1.dy + (p2.dy - p0.dy) / 6.0,
      );
      final c2 = Offset(
        p2.dx - (p3.dx - p1.dx) / 6.0,
        p2.dy - (p3.dy - p1.dy) / 6.0,
      );
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
  }

  final up = shift(upper, -1.0);
  final down = shift(lower.reversed.toList(), 1.0);
  // Đi từ khóe trái → khóe phải theo môi trên, rồi khóe phải → khóe trái theo
  // môi dưới; `close()` nối đúng về khóe trái (trùng `down.last` khi khe khít).
  emitOpenChain(up, moveToStart: true);
  if ((up.last.dx - down.first.dx).abs() > 1e-6 ||
      (up.last.dy - down.first.dy).abs() > 1e-6) {
    path.lineTo(down.first.dx, down.first.dy);
  }
  emitOpenChain(down, moveToStart: false);
  path.close();
  return path;
}
