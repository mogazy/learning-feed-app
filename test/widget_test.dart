import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osool/l10n/app_strings.dart';
import 'package:osool/models/content_item.dart';
import 'package:osool/models/diagram_item.dart';
import 'package:osool/services/diagram_service.dart';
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

  test('DiagramItem orderedKeywords fixes exact English subject first and deduplicates', () {
    const diagram = DiagramItem(
      id: 'diag-1',
      title: 'بنية الميتوكوندريا',
      englishSubject: 'Animal Cell Organelles',
      imageUrl: 'https://example.org/mito.png',
      sourceName: 'Wikimedia Commons',
      topicTitle: 'Cell Biology',
      relatedConcepts: ['ATP Synthase', 'animal cell organelles', 'Cristae', 'ATP Synthase'],
      licenseName: 'CC BY 4.0',
      allowsDownload: true,
    );

    expect(
      diagram.orderedKeywords,
      ['Animal Cell Organelles', 'ATP Synthase', 'Cristae'],
    );
  });

  test('DiagramService.isLicenseDownloadable and failed URL filtering work', () {
    expect(DiagramService.isLicenseDownloadable('CC BY-SA 4.0'), isTrue);
    expect(DiagramService.isLicenseDownloadable('Public Domain (NASA)'), isTrue);
    expect(DiagramService.isLicenseDownloadable('CC0 1.0'), isTrue);
    expect(DiagramService.isLicenseDownloadable('All Rights Reserved'), isFalse);
    expect(DiagramService.isLicenseDownloadable('Fair Use'), isFalse);

    const broken = DiagramItem(
      id: 'broken-1',
      title: 'Broken',
      imageUrl: 'https://example.org/broken-404.png',
      sourceName: 'Test',
      topicTitle: 'Test',
      licenseName: 'Public Domain',
      allowsDownload: true,
    );
    const valid = DiagramItem(
      id: 'valid-1',
      title: 'Valid',
      imageUrl: 'https://example.org/valid.png',
      sourceName: 'Test',
      topicTitle: 'Test',
      licenseName: 'Public Domain',
      allowsDownload: true,
    );

    DiagramService.instance.markUrlFailed(broken.imageUrl);
    final filtered = DiagramService.instance.filterValidItems([broken, valid]);
    expect(filtered.map((e) => e.id).toList(), ['valid-1']);
  });

  test('AppStrings exposes الصور title and concise Arabic rights notice', () {
    const s = AppStrings(true);
    expect(s.imagesTitle, 'الصور');
    expect(
      s.diagramRightsNotice,
      'حقوق الملكية لمصدر الصورة؛ التحميل والاستخدام وفق شروط الترخيص فقط.',
    );
  });
}
