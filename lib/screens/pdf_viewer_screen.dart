import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../state/app_state.dart';

class PdfViewerScreen extends StatefulWidget {
  final String title;
  final String pdfUrl;
  final String? sourceUrl;

  const PdfViewerScreen({
    super.key,
    required this.title,
    required this.pdfUrl,
    this.sourceUrl,
  });

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  final PdfViewerController _controller = PdfViewerController();
  int _currentPage = 1;
  int _totalPages = 0;

  Future<void> _showJumpToPageDialog() async {
    if (_totalPages <= 0) return;
    final s = context.read<AppState>().strings;
    final inputController = TextEditingController(text: '$_currentPage');
    final target = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.jumpToPage),
        content: TextField(
          controller: inputController,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            hintText: '${s.pageNumberHint} (1 - $_totalPages)',
          ),
          onSubmitted: (val) {
            final parsed = int.tryParse(val.trim());
            Navigator.of(ctx).pop(parsed);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () {
              final parsed = int.tryParse(inputController.text.trim());
              Navigator.of(ctx).pop(parsed);
            },
            child: Text(s.go),
          ),
        ],
      ),
    );
    inputController.dispose();

    if (target != null && mounted) {
      final clamped = target.clamp(1, _totalPages);
      await _controller.goToPage(pageNumber: clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>().strings;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (_totalPages > 0)
            TextButton.icon(
              onPressed: _showJumpToPageDialog,
              icon: const Icon(Icons.find_in_page_outlined, size: 18),
              label: Text(
                '$_currentPage / $_totalPages',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: s.share,
            onPressed: () {
              SharePlus.instance.share(
                ShareParams(text: '${widget.title}\n${widget.pdfUrl}'),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.open_in_new_rounded),
            tooltip: s.openInBrowser,
            onPressed: () async {
              final uri = Uri.tryParse(widget.sourceUrl ?? widget.pdfUrl);
              if (uri != null) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
          ),
        ],
      ),
      body: PdfViewer.uri(
        Uri.parse(widget.pdfUrl),
        controller: _controller,
        params: PdfViewerParams(
          onDocumentChanged: (document) {
            if (!mounted) return;
            setState(() {
              _totalPages = document?.pages.length ?? 0;
            });
          },
          onPageChanged: (pageNumber) {
            if (!mounted || pageNumber == null) return;
            setState(() {
              _currentPage = pageNumber;
            });
          },
          loadingBannerBuilder: (context, bytesDownloaded, totalBytes) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    value: (totalBytes != null && totalBytes > 0)
                        ? bytesDownloaded / totalBytes
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    s.openPdf,
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            );
          },
          errorBannerBuilder: (context, error, stackTrace, documentRef) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.picture_as_pdf_outlined,
                        size: 48, color: cs.error),
                    const SizedBox(height: 12),
                    Text(
                      error.toString(),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final uri =
                            Uri.tryParse(widget.sourceUrl ?? widget.pdfUrl);
                        if (uri != null) {
                          await launchUrl(uri,
                              mode: LaunchMode.externalApplication);
                        }
                      },
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: Text(s.openInBrowser),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
