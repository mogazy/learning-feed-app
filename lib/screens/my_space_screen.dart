import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../ads/lavexa_ads_config.dart';
import '../state/app_state.dart';
import 'ai_settings_screen.dart';
import 'filtered_items_screen.dart';
import 'settings_screen.dart';

class MySpaceScreen extends StatelessWidget {
  const MySpaceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Clickable Editorial Stats Card
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    s.stats,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: cs.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _ClickableStatTile(
                        label: s.viewed,
                        value: '${appState.viewedCount}',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const FilteredItemsScreen(
                              collectionType: ItemCollectionType.viewed,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _ClickableStatTile(
                        label: s.like,
                        value: '${appState.likedCount}',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const FilteredItemsScreen(
                              collectionType: ItemCollectionType.liked,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _ClickableStatTile(
                        label: s.saved,
                        value: '${appState.savedCount}',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const FilteredItemsScreen(
                              collectionType: ItemCollectionType.saved,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Clean Menu Hub
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _MenuTile(
                icon: Icons.bookmark_border_rounded,
                title: s.savedTitle,
                trailingText: '${appState.savedCount}',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const FilteredItemsScreen(
                      collectionType: ItemCollectionType.saved,
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
              _MenuTile(
                icon: Icons.download_done_rounded,
                title: s.downloadsTitle,
                trailingText: '${appState.downloadedCount}',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const FilteredItemsScreen(
                      collectionType: ItemCollectionType.downloaded,
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
              _MenuTile(
                icon: Icons.auto_awesome_outlined,
                title: s.aiAssistant,
                trailingText: appState.activeProvider.displayName,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const AiSettingsScreen(),
                  ),
                ),
              ),
              const Divider(height: 1),
              _MenuTile(
                icon: Icons.settings_outlined,
                title: s.settingsTitle,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SettingsScreen(),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const _InterestsCard(),
        const SizedBox(height: 16),
        const LavexaAdSlot(
          placement: LavexaAdPlacement.mySpaceInline,
        ),
        const SizedBox(height: 16),
        Column(
          children: [
            Text(
              'محمد فاضل العباسي',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: cs.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              'mo gazy • Lavender Supply',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _SocialIconButton(
                  icon: Icons.send_rounded,
                  tooltip: 'Telegram (@mo_gazy)',
                  url: 'https://t.me/mo_gazy',
                ),
                const SizedBox(width: 8),
                _SocialIconButton(
                  icon: Icons.camera_alt_outlined,
                  tooltip: 'Instagram (mo.fh.gazy)',
                  url: 'https://instagram.com/mo.fh.gazy',
                ),
                const SizedBox(width: 8),
                _SocialIconButton(
                  icon: Icons.play_circle_outline_rounded,
                  tooltip: 'YouTube (@UnderALabcoat)',
                  url: 'https://youtube.com/@UnderALabcoat',
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _SocialIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final String url;

  const _SocialIconButton({
    required this.icon,
    required this.tooltip,
    required this.url,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: tooltip,
      child: IconButton(
        tooltip: tooltip,
        onPressed: () async {
          final uri = Uri.parse(url);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          }
        },
        icon: Icon(icon, size: 22, color: cs.onSurfaceVariant),
      ),
    );
  }
}

class _InterestsCard extends StatefulWidget {
  const _InterestsCard();

  @override
  State<_InterestsCard> createState() => _InterestsCardState();
}

class _InterestsCardState extends State<_InterestsCard> {
  final TextEditingController _kwController = TextEditingController();

  @override
  void dispose() {
    _kwController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.keywords,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              s.englishInterestsNote,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.primary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _kwController,
                    decoration: InputDecoration(
                      hintText: s.addKeyword,
                      isDense: true,
                    ),
                    onSubmitted: (_) {
                      appState.addKeyword(
                          _kwController.text, _kwController.text);
                      _kwController.clear();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: () {
                    appState.addKeyword(_kwController.text, _kwController.text);
                    _kwController.clear();
                  },
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: appState.keywords.map((kw) {
                final label = appState.isArabic ? kw.termAr : kw.term;
                return InputChip(
                  label: Text(
                    '$label (${kw.weight.toStringAsFixed(1)})',
                    style: TextStyle(
                      decoration: kw.muted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  selected: !kw.muted,
                  onPressed: () => appState.toggleMuteKeyword(kw),
                  onDeleted: kw.id != null
                      ? () => appState.deleteKeyword(kw.id!)
                      : null,
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClickableStatTile extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _ClickableStatTile({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: cs.primary,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? trailingText;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.title,
    this.trailingText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon, color: cs.primary, size: 22),
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailingText != null)
            Text(
              trailingText!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
            ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
        ],
      ),
      onTap: onTap,
    );
  }
}
