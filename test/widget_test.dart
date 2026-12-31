import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:osool/l10n/app_strings.dart';
import 'package:osool/models/content_item.dart';
import 'package:osool/models/diagram_item.dart';
import 'package:osool/services/diagram_service.dart';
import 'package:osool/utils/text_direction_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  test('DiagramItem serializes and deserializes cleanly via JSON', () {
    const diagram = DiagramItem(
      id: 'diag-json-1',
      title: 'بنية الخلية الحيوانية',
      englishSubject: 'Animal Cell Organelles',
      imageUrl: 'https://example.org/cell.png',
      thumbnailUrl: 'https://example.org/cell-thumb.png',
      sourceName: 'Wikimedia Commons',
      sourceUrl: 'https://commons.wikimedia.org/wiki/File:Animal_cell.svg',
      topicTitle: 'Cell Biology',
      relatedConcepts: ['Mitochondria', 'Golgi Apparatus'],
      licenseName: 'Public Domain',
      allowsDownload: true,
      description: 'Annotated diagram of an animal cell.',
    );

    final restored = DiagramItem.fromJson(diagram.toJson());
    expect(restored.id, diagram.id);
    expect(restored.title, diagram.title);
    expect(restored.englishSubject, diagram.englishSubject);
    expect(restored.imageUrl, diagram.imageUrl);
    expect(restored.thumbnailUrl, diagram.thumbnailUrl);
    expect(restored.sourceUrl, diagram.sourceUrl);
    expect(restored.relatedConcepts, diagram.relatedConcepts);
    expect(restored.allowsDownload, isTrue);
    expect(restored.description, diagram.description);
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
      thumbnailUrl: 'https://example.org/broken-thumb-404.png',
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

    DiagramService.instance.markDiagramFailed(broken);
    final filtered = DiagramService.instance.filterValidItems([broken, valid]);
    expect(filtered.map((e) => e.id).toList(), ['valid-1']);
  });

  test('DiagramService persists liked, saved, and downloaded diagrams', () async {
    SharedPreferences.setMockInitialValues({});
    await DiagramService.instance.clearAllMarks();

    const diagram = DiagramItem(
      id: 'persist-1',
      title: 'Neuron Structure',
      englishSubject: 'Neuron Structure',
      imageUrl: 'https://example.org/neuron.png',
      sourceName: 'NIH',
      topicTitle: 'Neuroanatomy',
      licenseName: 'CC BY-SA 3.0',
      allowsDownload: true,
    );

    expect(await DiagramService.instance.toggleLike(diagram), isTrue);
    expect(await DiagramService.instance.toggleSave(diagram), isTrue);
    await DiagramService.instance.markDownloaded(diagram);

    final state = await DiagramService.instance.loadPersistedState();
    expect(state.liked.contains('persist-1'), isTrue);
    expect(state.saved.contains('persist-1'), isTrue);
    expect(state.downloaded.contains('persist-1'), isTrue);
    expect(state.savedItems.map((e) => e.id), ['persist-1']);
    expect(state.likedItems.map((e) => e.id), ['persist-1']);
    expect(state.downloadedItems.map((e) => e.id), ['persist-1']);

    await DiagramService.instance.clearAllMarks();
  });

  test('DiagramService.filterValidSeries keeps valid diagrams when one fails', () {
    const broken = DiagramItem(
      id: 'series-broken-1',
      title: 'Broken',
      imageUrl: 'https://example.org/series-broken.png',
      sourceName: 'Test',
      topicTitle: 'Test',
      licenseName: 'Public Domain',
      allowsDownload: true,
    );
    const valid = DiagramItem(
      id: 'series-valid-1',
      title: 'Valid',
      imageUrl: 'https://thumb.wikimedia.org/wikipedia/commons/thumb/4/48/Animal_cell_structure_en.svg/960px-Animal_cell_structure_en.svg.png',
      sourceName: 'Test',
      topicTitle: 'Test',
      licenseName: 'Public Domain',
      allowsDownload: true,
    );

    DiagramService.instance.markDiagramFailed(broken);
    final filtered = DiagramService.instance.filterValidSeries([
      const DiagramSeries(
        id: 's1',
        topicTitle: 'Broken Only',
        publisherName: 'Test',
        items: [broken],
      ),
      const DiagramSeries(
        id: 's2',
        topicTitle: 'Mixed',
        publisherName: 'Test',
        items: [broken, valid],
      ),
    ]);

    expect(filtered.length, 1);
    expect(filtered.first.id, 's2');
    expect(filtered.first.items.map((e) => e.id).toList(), ['series-valid-1']);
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
