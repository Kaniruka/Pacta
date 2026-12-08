import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pacta_icon_sizes.dart';
import 'national_focus_ai_access.dart';

/// 开放能力连接行的客户端品牌几何图标。
///
/// 路径来自定稿原型 V4 的 24×24 / 466.52×533.32 矢量；用纯 Dart
/// [CustomPainter] 绘制，不引入第三方 SVG 依赖。亮/暗品牌底色由
/// [nationalFocusClientBrandColors] 统一提供。
class NationalFocusClientIcon extends StatelessWidget {
  const NationalFocusClientIcon({
    super.key,
    required this.preset,
    this.size = PactaIconSizes.compact,
  });

  final NationalFocusAgentPreset preset;
  final double size;

  @override
  Widget build(BuildContext context) {
    final brand = nationalFocusClientBrandColors(context, preset);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _NationalFocusClientIconPainter(
          preset: preset,
          color: brand.foreground,
        ),
      ),
    );
  }
}

typedef NationalFocusClientBrand = ({Color background, Color foreground});

/// 客户端图标在亮/暗主题下的柔和品牌底色与前景色。
NationalFocusClientBrand nationalFocusClientBrandColors(
  BuildContext context,
  NationalFocusAgentPreset preset,
) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return switch (preset) {
    NationalFocusAgentPreset.antigravity =>
      dark
          ? (background: Color(0xff173059), foreground: Color(0xff8ab4f8))
          : (background: Color(0xffe8f0fe), foreground: Color(0xff1a73e8)),
    NationalFocusAgentPreset.claudeCode =>
      dark
          ? (background: Color(0xff3d2419), foreground: Color(0xfff4a582))
          : (background: Color(0xfffdece3), foreground: Color(0xffc85a32)),
    NationalFocusAgentPreset.codex =>
      dark
          ? (background: Color(0xff12332c), foreground: Color(0xff5eead4))
          : (background: Color(0xffe7f4ee), foreground: Color(0xff0f766e)),
    NationalFocusAgentPreset.dsh =>
      dark
          ? (background: Color(0xff1d2854), foreground: Color(0xff91a7ff))
          : (background: Color(0xffe8edff), foreground: Color(0xff3b5bdb)),
    NationalFocusAgentPreset.cursor =>
      dark
          ? (background: Color(0xff2d323b), foreground: Color(0xffe3e3e3))
          : (background: Color(0xffeceef2), foreground: Color(0xff1f2328)),
    NationalFocusAgentPreset.genericHttp =>
      dark
          ? (background: Color(0xff2b2e36), foreground: Color(0xffc4c7c5))
          : (background: Color(0xffe3eaf5), foreground: Color(0xff444746)),
    NationalFocusAgentPreset.urlToken =>
      dark
          ? (background: Color(0xff422d11), foreground: Color(0xfffbbf24))
          : (background: Color(0xfffef3c7), foreground: Color(0xffb45309)),
  };
}

class _NationalFocusClientIconPainter extends CustomPainter {
  const _NationalFocusClientIconPainter({
    required this.preset,
    required this.color,
  });

  final NationalFocusAgentPreset preset;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final spec =
        _clientGlyphs[preset] ??
        _clientGlyphs[NationalFocusAgentPreset.genericHttp]!;
    final scale = math.min(
      size.width / spec.viewBox.width,
      size.height / spec.viewBox.height,
    );
    final dx = (size.width - spec.viewBox.width * scale) / 2;
    final dy = (size.height - spec.viewBox.height * scale) / 2;
    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale);
    for (final layer in spec.layers) {
      final paint = Paint()
        ..color = color.withValues(alpha: layer.opacity)
        ..style = spec.stroked ? PaintingStyle.stroke : PaintingStyle.fill
        ..strokeWidth = spec.stroked ? 2 : 0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(layer.path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NationalFocusClientIconPainter oldDelegate) =>
      oldDelegate.preset != preset || oldDelegate.color != color;
}

class _ClientGlyphLayer {
  _ClientGlyphLayer(this.pathData, {this.opacity = 1});

  final String pathData;
  final double opacity;
  late final Path path = _SvgPathParser(pathData).parse();
}

class _ClientGlyphSpec {
  _ClientGlyphSpec({
    required this.viewBox,
    required this.layers,
    this.stroked = false,
  });

  final Size viewBox;
  final List<_ClientGlyphLayer> layers;
  final bool stroked;
}

final Map<NationalFocusAgentPreset, _ClientGlyphSpec> _clientGlyphs = {
  NationalFocusAgentPreset.antigravity: _ClientGlyphSpec(
    viewBox: const Size(24, 24),
    layers: [
      _ClientGlyphLayer(
        'M19.94 20.59c1.09.82 2.73.27 1.23-1.23C16.67 15 17.62 3 12.03 3 '
        'S7.39 15 2.89 19.36c-1.64 1.64.14 2.05 1.23 1.23c4.23-2.86 3.95-7.91  '
        '7.91-7.91s3.68 5.05 7.91 7.91',
      ),
    ],
  ),
  NationalFocusAgentPreset.claudeCode: _ClientGlyphSpec(
    viewBox: const Size(24, 24),
    layers: [
      _ClientGlyphLayer(
        'm4.714 15.956 4.718-2.648.079-.23-.08-.128h-.23l-.79-.048-2.695-.073 '
        '-2.337-.097-2.265-.122-.57-.121-.535-.704.055-.353.48-.321.685.06 '
        '1.518.104 2.277.157 1.651.098 2.447.255h.389l.054-.158-.133-.097 '
        '-.103-.098-2.356-1.596-2.55-1.688-1.336-.972-.722-.491L2 6.223 '
        'l-.158-1.008.656-.722.88.06.224.061.893.686 1.906 1.476 2.49 1.833 '
        '.364.304.146-.104.018-.072-.164-.274-1.354-2.446-1.445-2.49-.644-1.032 '
        '-.17-.619a3 3 0 0 1-.103-.729L6.287.133 6.7 0l.995.134.42.364.619 1.415 '
        'L9.735 4.14l1.555 3.03.455.898.243.832.09.255h.159V9.01l.127-1.706 '
        '.237-2.095.23-2.695.08-.76.376-.91.747-.492.583.28.48.685-.067.444 '
        '-.286 1.851-.558 2.903-.365 1.942h.213l.243-.242.983-1.306 1.652-2.064 '
        '.728-.82.85-.904.547-.431h1.032l.759 1.129-.34 1.166-1.063 1.347-.88 1.142 '
        '-1.263 1.7-.79 1.36.074.11.188-.02 2.853-.606 1.542-.28 1.84-.315.832.388 '
        '.09.395-.327.807-1.967.486-2.307.462-3.436.813-.043.03.049.061 1.548.146 '
        '.662.036h1.62l3.018.225.79.522.473.638-.08.485-1.213.62-1.64-.389 '
        '-3.825-.91-1.31-.329h-.183v.11l1.093 1.068 2.003 1.81 2.508 2.33 '
        '.127.578-.321.455-.34-.049-2.204-1.657-.85-.747-1.925-1.62h-.127v.17 '
        'l.443.649 2.343 3.521.122 1.08-.17.353-.607.213-.668-.122-1.372-1.924 '
        '-1.415-2.168-1.141-1.943-.14.08-.674 7.254-.316.37-.728.28-.607-.461 '
        '-.322-.747.322-1.476.388-1.924.316-1.53.285-1.9.17-.632-.012-.042-.14.018 '
        '-1.432 1.967-2.18 2.945-1.724 1.845-.413.164-.716-.37.066-.662.401-.589 '
        '2.386-3.036 1.439-1.882.929-1.086-.006-.158h-.055L4.138 18.56l-1.13.146 '
        '-.485-.456.06-.746.231-.243 1.907-1.312Z',
      ),
    ],
  ),
  NationalFocusAgentPreset.codex: _ClientGlyphSpec(
    viewBox: const Size(24, 24),
    layers: [
      _ClientGlyphLayer(
        'M10 2a4 4 0 0 1 3.46 1.99l.098.182.638-.368a4 4 0 0 1 5.475 5.446 '
        'l-.113.186.638.368a4 4 0 0 1-1.979 7.464L18 17.264V18a4 4 0 0 1 '
        '-7.459 2.01l-.1-.182-.637.368a4 4 0 0 1-5.475-5.446l.113-.186-.638-.368 '
        'a4 4 0 0 1 1.979-7.464L6 6.736V6a4 4 0 0 1 4-4m4.702 10.788-.068 4.059 '
        'a1 1 0 0 1-.391.777l-.109.072-1.956 1.13a2.002 2.002 0 0 0 3.817-.677 '
        'L16 18v-4.434l-1.298-.779Zm-2.033 1.946-3.55 1.97a1 1 0 0 1-.985-.008 '
        'l-1.956-1.13a2.001 2.001 0 0 0 2.626 2.898l3.84-2.217zm2.687-5.415 '
        '-1.323.735 3.482 2.089A1 1 0 0 1 18 13v2.259a2.002 2.002 0 0 0 1.196-3.723 '
        'zM6 8.74a2.001 2.001 0 0 0-1.328 3.64l.132.083 3.84 2.217 1.323-.735 '
        '-3.482-2.088a1 1 0 0 1-.477-.728L6 11zM10 4a2 2 0 0 0-2 2v4.434l1.298.779 '
        '.068-4.06a1 1 0 0 1 .5-.85l1.956-1.129A2 2 0 0 0 10 4m7.928 2.268 '
        'a2 2 0 0 0-2.594-.805l-.138.073-3.84 2.217-.025 1.513 3.55-1.97 '
        'a1 1 0 0 1 .868-.05l.117.058 1.957 1.13c.442-.62.51-1.465.105-2.166',
      ),
    ],
  ),
  NationalFocusAgentPreset.dsh: _ClientGlyphSpec(
    viewBox: const Size(24, 24),
    layers: [
      _ClientGlyphLayer(
        'M21.79 5.88c-.21-.1-.3.09-.43.2-.04.03-.08.08-.11.11-.31.33-.67.55 '
        '-1.14.52-.69-.04-1.28.18-1.8.71-.11-.65-.48-1.04-1.04-1.29-.29-.13 '
        '-.59-.26-.8-.54-.14-.2-.18-.42-.25-.64-.05-.13-.09-.27-.24-.29-.17-.03 '
        '-.23.11-.3.23-.26.48-.36 1-.35 1.53.02 1.2.53 2.15 1.53 2.83.11.08.14.16 '
        '.11.27-.07.23-.15.46-.22.69-.05.15-.11.18-.27.12a4.8 4.8 0 0 1-1.45-.98 '
        'c-.71-.69-1.36-1.45-2.16-2.05q-.285-.21-.57-.39c-.82-.8.11-1.45.32-1.53 '
        '.23-.08.08-.36-.65-.36s-1.39.25-2.24.57a2 2 0 0 1-.39.11 7.7 7.7 0 0 0 '
        '-2.4-.08c-1.57.17-2.82.92-3.75 2.19-1.11 1.52-1.37 3.25-1.05 5.06 '
        '.34 1.9 1.31 3.48 2.8 4.71 1.55 1.28 3.33 1.9 5.36 1.78 1.23-.07 2.61-.24 '
        ' 4.16-1.55.39.2.8.27 1.48.33.53.05 1.03-.03 1.7-.13.73-.16.68-.84.42-.96 '
        '-2.15-1-1.68-.6-2.11-.93 1.1-1.3 2.75-2.64 3.39-7 .05-.35 0-.57 0-.85 '
        '0-.17.04-.24.23-.26.55-.06 1.1-.23 1.55-.48 1.4-.76 1.96-2.01 2.09-3.52 '
        '.02-.23 0-.47-.24-.59zm-10.21 12.12c-2.09-1.64-3.1-2.18-3.52-2.16-.39.02 '
        '-.32.47-.23.76.09.29.21.49.37.74.11.17.19.42-.11.6-.67.42-1.84-.14-1.9-.17 '
        '-1.36-.8-2.5-1.86-3.3-3.31-.78-1.39-1.23-2.89-1.3-4.48-.02-.39.09-.52 '
        '.48-.59a4.7 4.7 0 0 1 1.53-.04c2.13.31 3.94 1.27 5.47 2.77.87.86 1.52 1.89 '
        ' 2.2 2.89.72 1.07 1.49 2.08 2.48 2.91.35.3.62.51.89.68-.8.09-2.14.11 '
        '-3.05-.61zm1-6.44a.31.31 0 1 1 .61 0 .31.31 0 1 1-.61 0zm3.11 1.6 '
        'c-.2.08-.4.15-.59.16-.3.01-.58-.1-.8-.25-.27-.23-.47-.36-.55-.76-.08-.4 '
        '.07-.72.33-.99.28-.29.62-.44 1.02-.45.4-.01.76.13 1.04.39.27.25.43.57.43.95 '
        '0 .35-.11.66-.28.95z',
      ),
    ],
  ),
  NationalFocusAgentPreset.cursor: _ClientGlyphSpec(
    viewBox: const Size(466.52, 533.32),
    layers: [
      _ClientGlyphLayer(
        'M233.37,266.66l231.16,133.46a16.45,16.45,0,0,1-6.03,6.03L242.44,530.89 '
        'a18.14,18.14,0,0,1-18.14,0L8.24,406.15a16.45,16.45,0,0,1-6.03-6.03Z',
        opacity: 0.45,
      ),
      _ClientGlyphLayer(
        'M233.37,0V266.66L2.21,400.12C.79,397.66,0,394.82,0,391.88V141.44 '
        'c0-5.89,3.14-11.32,8.24-14.27L224.29,2.43C227.1,.81,230.23,0,233.36,0Z',
        opacity: 0.72,
      ),
      _ClientGlyphLayer(
        'M233.37,266.66,8.24,141.44a16.45,16.45,0,0,1,6.03-6.03L224.29,2.43 '
        'a18.14,18.14,0,0,1,18.14,0l215.1,123.74a16.45,16.45,0,0,1,6.03,6.03Z',
        opacity: 0.92,
      ),
      _ClientGlyphLayer(
        'M448.35,142.54,231.93,267.49a10.7,10.7,0,0,0-5.36,9.25v234.3 '
        'c0,2.83,3.75,3.84,5.16,1.38L448.35,150.28c1.49-2.58,1.31-5.48,0-7.74Z',
      ),
    ],
  ),
  NationalFocusAgentPreset.genericHttp: _ClientGlyphSpec(
    viewBox: const Size(24, 24),
    stroked: true,
    layers: [
      _ClientGlyphLayer(
        'M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71 '
        'M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71',
      ),
    ],
  ),
  NationalFocusAgentPreset.urlToken: _ClientGlyphSpec(
    viewBox: const Size(24, 24),
    stroked: true,
    layers: [
      _ClientGlyphLayer(
        'M7.5 13a3.5 3.5 0 1 0 0 7a3.5 3.5 0 1 0 0-7 '
        'M10 14L19.5 4.5 M16 8l2.5 2.5 M18.5 5.5l2 2',
      ),
    ],
  ),
};

/// 最小 SVG 路径解析器，只覆盖原型用到的命令集。
///
/// path 数据是构建期常量，解析结果缓存在 [_ClientGlyphLayer.path] 上；
/// 这里只负责把相对/绝对命令与椭圆弧转成 Flutter [Path]。
class _SvgPathParser {
  _SvgPathParser(this.source);

  final String source;
  final Path _path = Path();
  int _index = 0;
  Offset _current = Offset.zero;
  Offset _subpathStart = Offset.zero;
  Offset? _lastCubicControl;
  Offset? _lastQuadraticControl;

  Path parse() {
    String? command;
    while (true) {
      _skipSeparators();
      if (_index >= source.length) break;
      final code = source.codeUnitAt(_index);
      if (_isCommandCode(code)) {
        command = source[_index];
        _index++;
      } else if (command == null) {
        throw FormatException('Unexpected SVG path token', source, _index);
      }
      if (command == 'M' || command == 'm') {
        final relative = command == 'm';
        final x = _readNumber();
        final y = _readNumber();
        _current = relative ? _current + Offset(x, y) : Offset(x, y);
        _path.moveTo(_current.dx, _current.dy);
        _subpathStart = _current;
        _resetControls();
        command = relative ? 'l' : 'L';
        continue;
      }
      if (command == 'L' || command == 'l') {
        final relative = command == 'l';
        final x = _readNumber();
        final y = _readNumber();
        _current = relative ? _current + Offset(x, y) : Offset(x, y);
        _path.lineTo(_current.dx, _current.dy);
        _resetControls();
        continue;
      }
      if (command == 'H' || command == 'h') {
        final relative = command == 'h';
        final x = _readNumber();
        _current = Offset(relative ? _current.dx + x : x, _current.dy);
        _path.lineTo(_current.dx, _current.dy);
        _resetControls();
        continue;
      }
      if (command == 'V' || command == 'v') {
        final relative = command == 'v';
        final y = _readNumber();
        _current = Offset(_current.dx, relative ? _current.dy + y : y);
        _path.lineTo(_current.dx, _current.dy);
        _resetControls();
        continue;
      }
      if (command == 'C' || command == 'c') {
        final relative = command == 'c';
        final x1 = _readNumber();
        final y1 = _readNumber();
        final x2 = _readNumber();
        final y2 = _readNumber();
        final x = _readNumber();
        final y = _readNumber();
        final control1 = relative ? _current + Offset(x1, y1) : Offset(x1, y1);
        final control2 = relative ? _current + Offset(x2, y2) : Offset(x2, y2);
        _current = relative ? _current + Offset(x, y) : Offset(x, y);
        _path.cubicTo(
          control1.dx,
          control1.dy,
          control2.dx,
          control2.dy,
          _current.dx,
          _current.dy,
        );
        _lastCubicControl = control2;
        _lastQuadraticControl = null;
        continue;
      }
      if (command == 'S' || command == 's') {
        final relative = command == 's';
        final x2 = _readNumber();
        final y2 = _readNumber();
        final x = _readNumber();
        final y = _readNumber();
        final control1 = _lastCubicControl == null
            ? _current
            : _current * 2 - _lastCubicControl!;
        final control2 = relative ? _current + Offset(x2, y2) : Offset(x2, y2);
        _current = relative ? _current + Offset(x, y) : Offset(x, y);
        _path.cubicTo(
          control1.dx,
          control1.dy,
          control2.dx,
          control2.dy,
          _current.dx,
          _current.dy,
        );
        _lastCubicControl = control2;
        _lastQuadraticControl = null;
        continue;
      }
      if (command == 'Q' || command == 'q') {
        final relative = command == 'q';
        final x1 = _readNumber();
        final y1 = _readNumber();
        final x = _readNumber();
        final y = _readNumber();
        final control = relative ? _current + Offset(x1, y1) : Offset(x1, y1);
        _current = relative ? _current + Offset(x, y) : Offset(x, y);
        _path.quadraticBezierTo(
          control.dx,
          control.dy,
          _current.dx,
          _current.dy,
        );
        _lastQuadraticControl = control;
        _lastCubicControl = null;
        continue;
      }
      if (command == 'T' || command == 't') {
        final relative = command == 't';
        final x = _readNumber();
        final y = _readNumber();
        final control = _lastQuadraticControl == null
            ? _current
            : _current * 2 - _lastQuadraticControl!;
        _current = relative ? _current + Offset(x, y) : Offset(x, y);
        _path.quadraticBezierTo(
          control.dx,
          control.dy,
          _current.dx,
          _current.dy,
        );
        _lastQuadraticControl = control;
        _lastCubicControl = null;
        continue;
      }
      if (command == 'A' || command == 'a') {
        final relative = command == 'a';
        final rx = _readNumber().abs();
        final ry = _readNumber().abs();
        final rotation = _readNumber();
        final largeArc = _readNumber() != 0;
        final sweep = _readNumber() != 0;
        final x = _readNumber();
        final y = _readNumber();
        final end = relative ? _current + Offset(x, y) : Offset(x, y);
        if (rx == 0 || ry == 0) {
          _path.lineTo(end.dx, end.dy);
        } else if (end != _current) {
          _path.arcToPoint(
            end,
            radius: Radius.elliptical(rx, ry),
            rotation: rotation * math.pi / 180,
            largeArc: largeArc,
            clockwise: sweep,
          );
        }
        _current = end;
        _resetControls();
        continue;
      }
      if (command == 'Z' || command == 'z') {
        _path.close();
        _current = _subpathStart;
        _resetControls();
        command = null;
        continue;
      }
      throw FormatException(
        'Unsupported SVG command "$command"',
        source,
        _index,
      );
    }
    return _path;
  }

  void _resetControls() {
    _lastCubicControl = null;
    _lastQuadraticControl = null;
  }

  void _skipSeparators() {
    while (_index < source.length) {
      final code = source.codeUnitAt(_index);
      if (code == 0x20 ||
          code == 0x09 ||
          code == 0x0a ||
          code == 0x0d ||
          code == 0x2c) {
        _index++;
      } else {
        break;
      }
    }
  }

  double _readNumber() {
    _skipSeparators();
    final start = _index;
    if (_index < source.length &&
        (source.codeUnitAt(_index) == 0x2b ||
            source.codeUnitAt(_index) == 0x2d)) {
      _index++;
    }
    var hasDigits = false;
    while (_index < source.length && _isDigit(source.codeUnitAt(_index))) {
      _index++;
      hasDigits = true;
    }
    if (_index < source.length && source.codeUnitAt(_index) == 0x2e) {
      _index++;
      while (_index < source.length && _isDigit(source.codeUnitAt(_index))) {
        _index++;
        hasDigits = true;
      }
    }
    if (!hasDigits) {
      throw FormatException('Expected SVG number', source, _index);
    }
    if (_index < source.length &&
        (source.codeUnitAt(_index) == 0x65 ||
            source.codeUnitAt(_index) == 0x45)) {
      final exponentStart = _index;
      _index++;
      if (_index < source.length &&
          (source.codeUnitAt(_index) == 0x2b ||
              source.codeUnitAt(_index) == 0x2d)) {
        _index++;
      }
      var exponentDigits = 0;
      while (_index < source.length && _isDigit(source.codeUnitAt(_index))) {
        _index++;
        exponentDigits++;
      }
      if (exponentDigits == 0) _index = exponentStart;
    }
    return double.parse(source.substring(start, _index));
  }

  static bool _isDigit(int code) => code >= 0x30 && code <= 0x39;

  static bool _isCommandCode(int code) {
    switch (code) {
      case 0x4d: // M
      case 0x6d: // m
      case 0x4c: // L
      case 0x6c: // l
      case 0x48: // H
      case 0x68: // h
      case 0x56: // V
      case 0x76: // v
      case 0x43: // C
      case 0x63: // c
      case 0x53: // S
      case 0x73: // s
      case 0x51: // Q
      case 0x71: // q
      case 0x54: // T
      case 0x74: // t
      case 0x41: // A
      case 0x61: // a
      case 0x5a: // Z
      case 0x7a: // z
        return true;
      default:
        return false;
    }
  }
}
