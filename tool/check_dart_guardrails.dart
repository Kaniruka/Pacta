import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';

import 'dart_guardrails/file_length_baseline.dart';
import 'dart_guardrails/rules.dart';

/// Single-pass Dart & Android Kotlin static guardrail CLI.
///
/// Parses each handwritten Dart file under `lib/`, `test/`, `integration_test/`,
/// `test_driver/`, and `tool/` exactly once, running UI AST guardrails,
/// test-integrity (`ignore` / `skip`) checks, and ratcheting file-length limits.
///
/// Exit codes:
///   0  all guardrails passed
///   1  one or more violations found
void main() {
  final stopwatch = Stopwatch()..start();
  final violations = <GuardrailViolation>[];
  final productionLineCounts = <String, int>{};
  var dartFilesChecked = 0;

  // 1. Production Dart (`lib/`): UI AST + zero-ignore + ratcheting file length.
  for (final file in _dartFilesUnder(const <String>['lib'])) {
    final path = _relativePath(file);
    final source = file.readAsStringSync();
    final parsed = parseString(content: source, throwIfDiagnostics: false);
    dartFilesChecked++;

    if (path.startsWith('lib/src/')) {
      violations.addAll(
        checkProductionUiAst(
          path: path,
          unit: parsed.unit,
          lineInfo: parsed.lineInfo,
        ),
      );
    }
    violations.addAll(
      checkDisallowedIgnores(
        path: path,
        unit: parsed.unit,
        lineInfo: parsed.lineInfo,
        allowedRules: const <String>{},
      ),
    );
    violations.addAll(checkRemovedArtifacts(path: path, source: source));
    final lines = countLines(source);
    productionLineCounts[path] = lines;
    final lengthViolation = checkFileLength(
      path: path,
      lineCount: lines,
      defaultMaxLines: defaultMaxProductionFileLines,
      baselineMaxLines: productionFileLengthBaseline,
    );
    if (lengthViolation != null) violations.add(lengthViolation);
  }

  violations.addAll(
    checkBaselineHygiene(
      actualLineCounts: productionLineCounts,
      defaultMaxLines: defaultMaxProductionFileLines,
      baselineMaxLines: productionFileLengthBaseline,
    ),
  );

  // 2. Guardrail tooling Dart (`tool/check_dart_guardrails.dart` & `tool/dart_guardrails/`): zero-ignore.
  for (final file in _dartFilesUnder(const <String>['tool'])) {
    final path = _relativePath(file);
    if (path != 'tool/check_dart_guardrails.dart' &&
        !path.startsWith('tool/dart_guardrails/')) {
      continue;
    }
    final source = file.readAsStringSync();
    final parsed = parseString(content: source, throwIfDiagnostics: false);
    dartFilesChecked++;
    violations.addAll(
      checkDisallowedIgnores(
        path: path,
        unit: parsed.unit,
        lineInfo: parsed.lineInfo,
        allowedRules: const <String>{},
      ),
    );
  }

  // 3. Test & driver Dart (`test/`, `integration_test/`, `test_driver/`).
  for (final file in _dartFilesUnder(const <String>[
    'test',
    'integration_test',
    'test_driver',
  ])) {
    final path = _relativePath(file);
    final source = file.readAsStringSync();
    final parsed = parseString(content: source, throwIfDiagnostics: false);
    dartFilesChecked++;
    violations.addAll(
      checkDisallowedIgnores(
        path: path,
        unit: parsed.unit,
        lineInfo: parsed.lineInfo,
        allowedRules: const <String>{'avoid_print'},
      ),
    );
    if (path.startsWith('test/')) {
      violations.addAll(
        checkDisallowedTestSkips(
          path: path,
          unit: parsed.unit,
          lineInfo: parsed.lineInfo,
          // A unit test that only runs on one desktop OS hides behavior behind
          // the host instead of testing the seam; the notification suites run
          // cross-platform through their delivery adapters.
          allowedSkipExpressions: const <String>{},
        ),
      );
    }
  }

  // 4. Android Kotlin native notification sources: middot ban.
  var kotlinFilesChecked = 0;
  final kotlinDir = Directory('android/app/src/main/kotlin/com/rukani/pacta');
  if (kotlinDir.existsSync()) {
    for (final entity in kotlinDir.listSync(recursive: true)) {
      if (entity is! File) continue;
      final path = _relativePath(entity);
      if (!path.endsWith('.kt')) continue;
      kotlinFilesChecked++;
      violations.addAll(
        checkKotlinMiddot(path: path, source: entity.readAsStringSync()),
      );
    }
  }

  stopwatch.stop();
  if (violations.isEmpty) {
    stdout.writeln(
      'dart guardrails: OK ($dartFilesChecked Dart + $kotlinFilesChecked Kotlin '
      'file(s) checked in single pass, ${stopwatch.elapsedMilliseconds}ms)',
    );
    return;
  }

  stderr.writeln('dart guardrails: ${violations.length} violation(s) found:');
  for (final violation in violations) {
    stderr.writeln('  ${violation.format()}');
  }
  exitCode = 1;
}

String _relativePath(File file) => file.path.replaceAll('\\', '/');

List<File> _dartFilesUnder(Iterable<String> roots) {
  final files = <File>[];
  for (final root in roots) {
    final directory = Directory(root);
    if (!directory.existsSync()) continue;
    for (final entity in directory.listSync(recursive: true)) {
      if (entity is! File) continue;
      final path = _relativePath(entity);
      if (!path.endsWith('.dart') || path.endsWith('.g.dart')) continue;
      files.add(entity);
    }
  }
  files.sort((a, b) => _relativePath(a).compareTo(_relativePath(b)));
  return files;
}
