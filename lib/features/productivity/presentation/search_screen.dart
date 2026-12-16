import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../notebooks/presentation/note_editor_screen.dart';
import '../../planner/state/planner_providers.dart';
import '../services/productivity_service.dart';

/// Full-text search across sheet text, recognized handwriting, and attachment names.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  bool _onlyCurrentPlanner = false;
  List<SearchResultItem> _results = const [];
  bool _isSearching = false;
  bool _hasSearched = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String rawQuery, {bool saveHistory = true}) async {
    final q = rawQuery.trim();
    if (q.isEmpty) {
      setState(() {
        _results = const [];
        _hasSearched = false;
      });
      return;
    }

    setState(() => _isSearching = true);
    final activePlanner = ref.read(activePlannerProvider);
    final res = await ref.read(productivityServiceProvider).searchAll(
          query: q,
          plannerIdFilter: _onlyCurrentPlanner ? activePlanner.id : null,
        );

    if (saveHistory) {
      await ref.read(settingsProvider.notifier).update((s) {
        final next = [
          q,
          ...s.recentSearches.where((e) => e.toLowerCase() != q.toLowerCase()),
        ].take(12).toList();
        return s.copyWith(recentSearches: next);
      });
    }

    if (mounted) {
      setState(() {
        _results = res;
        _isSearching = false;
        _hasSearched = true;
      });
    }
  }

  Future<void> _removeRecent(String term) async {
    await ref.read(settingsProvider.notifier).update(
          (s) => s.copyWith(
            recentSearches: s.recentSearches.where((e) => e != term).toList(),
          ),
        );
  }

  void _openResult(SearchResultItem item) {
    if (item.matchSource == SearchMatchSource.note && item.noteId != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => NoteEditorScreen(noteId: item.noteId!),
        ),
      );
      return;
    }
    ref.read(plannersProvider.notifier).selectPlanner(item.plannerId);
    final parsed = DateTime.tryParse(item.dateKey);
    if (parsed != null) {
      ref.read(navigationProvider.notifier).jumpToDate(parsed);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Cerca nei fogli, foto e calligrafia…',
            border: InputBorder.none,
          ),
          onSubmitted: (v) => _runSearch(v),
          onChanged: (v) {
            if (v.trim().isEmpty) {
              setState(() {
                _results = const [];
                _hasSearched = false;
              });
            }
          },
        ),
        actions: [
          IconButton(
            tooltip: 'Cerca',
            icon: const Icon(Icons.search),
            onPressed: () => _runSearch(_controller.text),
          ),
        ],
      ),
      body: Column(
        children: [
          SwitchListTile(
            dense: true,
            title: const Text('Cerca solo nel planner corrente'),
            value: _onlyCurrentPlanner,
            onChanged: (v) {
              setState(() => _onlyCurrentPlanner = v);
              if (_controller.text.trim().isNotEmpty) {
                _runSearch(_controller.text, saveHistory: false);
              }
            },
          ),
          if (!_hasSearched && settings.recentSearches.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Ricerca recente',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final term in settings.recentSearches)
                      InputChip(
                        label: Text(term),
                        onPressed: () {
                          _controller.text = term;
                          _runSearch(term);
                        },
                        onDeleted: () => _removeRecent(term),
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (_isSearching)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (_hasSearched && _results.isEmpty)
            const Expanded(
              child: Center(child: Text('Nessun risultato trovato')),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: _results.length,
                itemBuilder: (context, index) {
                  final r = _results[index];
                  return ListTile(
                    leading: Icon(switch (r.matchSource) {
                      SearchMatchSource.text => Icons.notes,
                      SearchMatchSource.handwriting => Icons.draw_outlined,
                      SearchMatchSource.attachment => Icons.attach_file,
                      SearchMatchSource.note => Icons.sticky_note_2_outlined,
                    }),
                    title: Text(
                      r.snippet,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${r.plannerName} • ${r.dateKey} • ${r.matchSource.labelIt}',
                    ),
                    onTap: () => _openResult(r),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
