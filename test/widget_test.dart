import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osool/models/content_item.dart';
import 'package:osool/utils/text_direction_helper.dart';

void main() {
  test('detectTextDirection detects Arabic as RTL and English as LTR', () {
    expect(detectTextDirection('أصول المعرفة'), TextDirection.rtl);
    expect(detectTextDirection('Attention Is All You Need'), TextDirection.ltr);
  });

  test('ContentItem serializes and deserializes notes, DOI, and AI summary', () {
    final now = DateTime.utc(2026, 12, 25);
    final item = ContentItem(
      id: 'paper-1',
      title: 'Sample Research Paper',
      url: 'https://doi.org/10.1000/xyz123',
      sourceName: 'Journal',
      type: ContentType.research,
      doi: '10.1000/xyz123',
      aiSummary: '## Summary\nKey points.',
      notes: 'Important reading note.',
      keywords: ['AI', 'Neuroscience'],
      isSaved: true,
      createdAt: now,
    );

    final map = item.toMap();
    final restored = ContentItem.fromMap(map);

    expect(restored.id, item.id);
    expect(restored.doi, '10.1000/xyz123');
    expect(restored.aiSummary, '## Summary\nKey points.');
    expect(restored.notes, 'Important reading note.');
    expect(restored.keywords, ['AI', 'Neuroscience']);
    expect(restored.isSaved, isTrue);
  });
}
