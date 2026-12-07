import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pacta/src/profile/avatar_crop_page.dart';
import 'package:pacta/src/profile/avatar_image.dart';
import 'package:pacta/src/profile/avatar_picker.dart';
import 'package:pacta/src/profile/profile_edit_page.dart';
import 'package:pacta/src/profile/profile_repository.dart';

import '../support/test_database.dart';

class _SequenceAvatarPicker implements AvatarPicker {
  _SequenceAvatarPicker(this._responses);

  final List<Uint8List?> _responses;
  int _index = 0;

  @override
  Future<Uint8List?> pickSingleImage() async {
    if (_index >= _responses.length) return null;
    return _responses[_index++];
  }
}

/// 生成一张左右分区的有效 PNG（左红右蓝，中间带绿色标记），方便验证缩放、平移与重置。
Future<Uint8List> _createQuadrantPngBytes({
  int width = 400,
  int height = 200,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width / 2, height.toDouble()),
    Paint()..color = const Color(0xFFFF0000),
  );
  canvas.drawRect(
    Rect.fromLTWH(width / 2, 0, width / 2, height.toDouble()),
    Paint()..color = const Color(0xFF0000FF),
  );
  canvas.drawRect(
    Rect.fromCenter(
      center: Offset(width / 2, height / 2),
      width: 40,
      height: 40,
    ),
    Paint()..color = const Color(0xFF00FF00),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

Future<Color> _sampleCenterPixel(Uint8List pngBytes) async {
  final codec = await ui.instantiateImageCodec(pngBytes);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  try {
    expect(image.width, image.height);
    expect(image.width, lessThanOrEqualTo(maxAvatarEdgePixels));
    final pixels = (await image.toByteData())!;
    final x = image.width ~/ 2;
    final y = image.height ~/ 2;
    final offset = (y * image.width + x) * 4;
    return Color.fromARGB(
      pixels.getUint8(offset + 3),
      pixels.getUint8(offset),
      pixels.getUint8(offset + 1),
      pixels.getUint8(offset + 2),
    );
  } finally {
    image.dispose();
    codec.dispose();
  }
}

void main() {
  testWidgets('使用有效 PNG 渲染圆形预览、缩放滑杆、重置与确认按钮', (tester) async {
    final image = await tester.runAsync(() async {
      final png = await _createQuadrantPngBytes();
      return decodeAvatarForCrop(png);
    });
    addTearDown(() => image!.dispose());

    await tester.pumpWidget(MaterialApp(home: AvatarCropPage(image: image!)));
    await tester.pumpAndSettle();

    expect(find.text('裁剪头像'), findsOneWidget);
    expect(find.text('取消'), findsOneWidget);
    expect(find.text('拖动图片调整位置，双指或滑杆缩放。'), findsOneWidget);
    expect(find.text('缩放'), findsOneWidget);
    expect(find.text('重置'), findsOneWidget);
    expect(find.text('使用此头像'), findsOneWidget);

    final viewport = find.byKey(const ValueKey('avatar-crop-viewport'));
    expect(viewport, findsOneWidget);
    expect(
      find.descendant(of: viewport, matching: find.byType(ClipOval)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: viewport, matching: find.byType(CustomPaint)),
      findsOneWidget,
    );

    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.min, 1);
    expect(slider.max, 4);
    expect(slider.value, 1);
    expect(slider.semanticFormatterCallback?.call(2.5), '缩放 2.5 倍');
  });

  testWidgets('缩放滑杆调整比例、重置恢复默认居中并可正常确认输出裁剪 PNG', (tester) async {
    final image = await tester.runAsync(() async {
      final png = await _createQuadrantPngBytes();
      return decodeAvatarForCrop(png);
    });
    addTearDown(() => image!.dispose());

    Uint8List? croppedBytes;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  croppedBytes = await Navigator.of(context).push<Uint8List>(
                    MaterialPageRoute<Uint8List>(
                      builder: (_) => AvatarCropPage(image: image!),
                    ),
                  );
                },
                child: const Text('打开裁剪'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开裁剪'));
    await tester.pumpAndSettle();

    // 拖动滑杆向右放大。
    final sliderFinder = find.byType(Slider);
    await tester.tapAt(
      tester.getTopRight(sliderFinder) - const Offset(24, -24),
    );
    await tester.pump();
    expect(tester.widget<Slider>(sliderFinder).value, greaterThan(1.5));

    // 向左拖动图片把右侧蓝色区域拉进取景框，再点「重置」恢复默认居中（绿色中心）。
    await tester.timedDrag(
      find.byKey(const ValueKey('avatar-crop-viewport')),
      const Offset(-200, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pump();

    await tester.tap(find.text('重置'));
    await tester.pump();
    expect(tester.widget<Slider>(sliderFinder).value, 1.0);

    await tester.runAsync(() async {
      await tester.tap(find.text('使用此头像'));
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await tester.pumpAndSettle();

    expect(find.text('打开裁剪'), findsOneWidget);
    expect(croppedBytes, isNotNull);
    expect(detectAvatarFormat(croppedBytes!), AvatarImageFormat.png);
    expect(croppedBytes!.length, lessThanOrEqualTo(maxAvatarStoredBytes));

    final centerColor = await tester.runAsync(
      () => _sampleCenterPixel(croppedBytes!),
    );
    // 重置后取景框回到原图正中绿色标记块。
    expect((centerColor!.g * 255).round(), greaterThan(220));
    expect((centerColor.r * 255).round(), lessThan(40));
    expect((centerColor.b * 255).round(), lessThan(40));
  });

  testWidgets('拖动取景框后确认输出对应裁剪区域，取消返回 null', (tester) async {
    final image = await tester.runAsync(() async {
      final png = await _createQuadrantPngBytes();
      return decodeAvatarForCrop(png);
    });
    addTearDown(() => image!.dispose());

    Uint8List? result = Uint8List.fromList([1]);
    var poppedCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<Uint8List>(
                    MaterialPageRoute<Uint8List>(
                      builder: (_) => AvatarCropPage(image: image!),
                    ),
                  );
                  poppedCount++;
                },
                child: const Text('打开裁剪'),
              ),
            ),
          ),
        ),
      ),
    );

    // 第一次：点击「取消」应返回 null。
    await tester.tap(find.text('打开裁剪'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(poppedCount, 1);
    expect(result, isNull);

    // 第二次：向左侧拖出右侧蓝色区域并确认，输出中心像素应为蓝色。
    await tester.tap(find.text('打开裁剪'));
    await tester.pumpAndSettle();
    await tester.timedDrag(
      find.byKey(const ValueKey('avatar-crop-viewport')),
      const Offset(-300, 0),
      const Duration(milliseconds: 300),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.text('使用此头像'));
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await tester.pumpAndSettle();

    expect(poppedCount, 2);
    expect(result, isNotNull);
    final centerColor = await tester.runAsync(
      () => _sampleCenterPixel(result!),
    );
    expect((centerColor!.b * 255).round(), greaterThan(220));
    expect((centerColor.r * 255).round(), lessThan(40));
  });

  testWidgets('矮屏视口允许滚动触达按钮且确认流程保持可用', (tester) async {
    tester.view.physicalSize = const Size(400, 320);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final image = await tester.runAsync(() async {
      final png = await _createQuadrantPngBytes(width: 200, height: 200);
      return decodeAvatarForCrop(png);
    });
    addTearDown(() => image!.dispose());

    await tester.pumpWidget(MaterialApp(home: AvatarCropPage(image: image!)));
    await tester.pumpAndSettle();

    final scrollView = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    expect(scrollView.physics, isNull);
    expect(find.text('使用此头像'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('无效或损坏的图片字节在解码与选图入口被拒绝并展示可读错误提示，不进入裁剪页', (tester) async {
    // 1. 损坏或不支持的图片字节由 decodeAvatarForCrop 直接拒绝。
    await expectLater(
      decodeAvatarForCrop(Uint8List(0)),
      throwsA(isA<AvatarValidationException>()),
    );
    await expectLater(
      decodeAvatarForCrop(Uint8List.fromList(const [0x00, 0x01, 0x02, 0x03])),
      throwsA(
        isA<AvatarValidationException>().having(
          (error) => error.message,
          'message',
          '仅支持 PNG 或 JPEG 图片。',
        ),
      ),
    );
    final corruptedPng = Uint8List.fromList(const [
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0xDE,
      0xAD,
      0xBE,
      0xEF,
    ]);
    final corruptedError = await tester.runAsync<Object?>(() async {
      try {
        await decodeAvatarForCrop(corruptedPng);
        return null;
      } catch (error) {
        return error;
      }
    });
    expect(corruptedError, isNotNull);

    // 2. 在资料编辑入口选中不支持格式或损坏 PNG 时，停留在当前页并展示错误提示，不压入裁剪页。
    final db = openTestDatabase();
    addTearDown(db.close);
    final repository = LocalProfileRepository(
      database: db,
      userId: 'avatar-crop-invalid-user',
    );
    addTearDown(repository.dispose);
    final picker = _SequenceAvatarPicker([
      Uint8List.fromList(const [0x01, 0x02, 0x03, 0x04]),
      corruptedPng,
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: ProfileEditPage(repository: repository, avatarPicker: picker),
      ),
    );
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      await tester.tap(find.text('选择头像'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();

    expect(find.byType(AvatarCropPage), findsNothing);
    expect(find.text('仅支持 PNG 或 JPEG 图片。'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('选择头像'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();

    expect(find.byType(AvatarCropPage), findsNothing);
    expect(find.text('仅支持 PNG 或 JPEG 图片。'), findsNothing);
    expect(find.textContaining('Invalid image data'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
