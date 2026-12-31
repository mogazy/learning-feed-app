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

  test('DiagramItem orderedKeywords fixes topic title first and deduplicates', () {
    const diagram = DiagramItem(
      id: 'diag-1',
      title: 'Mitochondrion',
      imageUrl: 'https://example.org/mito.png',
      sourceName: 'OpenStax',
      topicTitle: 'Cell Biology',
      relatedConcepts: ['ATP Synthase', 'cell biology', 'Cristae', 'ATP Synthase'],
      licenseName: 'CC BY 4.0',
      allowsDownload: true,
    );

    expect(
      diagram.orderedKeywords,
      ['Cell Biology', 'ATP Synthase', 'Cristae'],
    );
  });

  test('DiagramService.isLicenseDownloadable checks explicit license rights', () {
    expect(DiagramService.isLicenseDownloadable('CC BY-SA 4.0'), isTrue);
    expect(DiagramService.isLicenseDownloadable('Public Domain (NASA)'), isTrue);
    expect(DiagramService.isLicenseDownloadable('CC0 1.0'), isTrue);
    expect(DiagramService.isLicenseDownloadable('All Rights Reserved'), isFalse);
    expect(DiagramService.isLicenseDownloadable('Fair Use'), isFalse);
  });

  test('AppStrings exposes الصور title and exact Arabic rights notice', () {
    const s = AppStrings(true);
    expect(s.imagesTitle, 'الصور');
    expect(
      s.diagramRightsNotice,
      'تعود حقوق هذه الصورة إلى مصدرها أو ناشرها الأصلي، وقد تخضع لحقوق الملكية الفكرية أو شروط ترخيص محددة؛ التحميل أو الاستخدام يبقى خاضعاً لحدود الترخيص المسموحة.',
    );
  });
}
