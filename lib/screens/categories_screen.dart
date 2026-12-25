import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/content_item.dart';
import '../state/app_state.dart';
import '../widgets/feed_card.dart';
import 'reader_screen.dart';
import 'video_player_screen.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final categories = [
      s.all,
      s.clips,
      s.research,
      s.articles,
      s.quickClips,
    ];

    final filtered = appState.recommendedFeed.where((item) {
      switch (_selectedIndex) {
        case 1:
          return item.type == ContentType.video;
        case 2:
          return item.type == ContentType.research;
        case 3:
          return item.type == ContentType.article;
        case 4:
          return item.type == ContentType.short;
        default:
          return true;
      }
    }).toList();

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: List.generate(categories.length, (i) {
              return Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(categories[i]),
                  selected: _selectedIndex == i,
                  onSelected: (_) => setState(() => _selectedIndex = i),
                ),
              );
            }),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final item = filtered[index];
              return FeedCard(
                item: item,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => item.type.isYouTube
                          ? VideoPlayerScreen(item: item)
                          : ReaderScreen(item: item),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
