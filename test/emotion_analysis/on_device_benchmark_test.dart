import 'dart:io';

import 'package:cognicare_ai/features/emotion_analysis/services/text_emotion_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';

/// Measures the offline (on-device) text analyser on the same dementia
/// benchmark the server models are evaluated on
/// (emotion_service/evaluation/data/dementia_text_benchmark.csv).
void main() {
  test('on-device analyser accuracy on the dementia benchmark', () {
    final file = File('emotion_service/evaluation/data/dementia_text_benchmark.csv');
    final lines = file.readAsLinesSync().skip(1).where((l) => l.trim().isNotEmpty);
    const analyzer = TextEmotionAnalyzer();
    final correct = <String, int>{};
    final total = <String, int>{};
    for (final line in lines) {
      final first = line.indexOf(',');
      final second = line.indexOf(',', first + 1);
      final split = line.substring(0, first);
      final label = line.substring(first + 1, second);
      final text = line.substring(second + 1);
      total[split] = (total[split] ?? 0) + 1;
      if (analyzer.analyze(text).state?.name == label) {
        correct[split] = (correct[split] ?? 0) + 1;
      }
    }
    for (final split in total.keys) {
      final accuracy = (correct[split] ?? 0) / total[split]!;
      // ignore: avoid_print
      print('on-device $split: ${(accuracy * 100).toStringAsFixed(1)}% '
          '(${correct[split] ?? 0}/${total[split]})');
      // A floor, so a lexicon change that breaks the fallback is caught.
      expect(accuracy, greaterThan(0.6), reason: split);
    }
  });
}
