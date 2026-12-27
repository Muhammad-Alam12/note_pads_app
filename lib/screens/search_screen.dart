import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../widgets/common.dart';
import 'nav.dart';

/// Searches across notes, documents, sheets, khata and expenses.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _q = '';

  IconData _icon(String kind) => switch (kind) {
    'Document' => Icons.description,
    'Sheet' => Icons.grid_on,
    'Khata' => Icons.menu_book,
    'Expense' || 'Income' => Icons.receipt_long,
    _ => Icons.sticky_note_2,
  };

  @override
  Widget build(BuildContext context) {
    final hits = context.watch<AppStore>().searchAll(_q);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Search everything', border: InputBorder.none, filled: false),
          onChanged: (v) => setState(() => _q = v),
        ),
      ),
      body: _q.trim().isEmpty
          ? const EmptyState(
              icon: Icons.manage_search,
              title: 'Search everything',
              subtitle: 'Notes, checklists, documents, sheets, khata and expenses.',
            )
          : hits.isEmpty
          ? const EmptyState(icon: Icons.search_off, title: 'No results')
          : ListView.builder(
              itemCount: hits.length,
              itemBuilder: (_, i) => ListTile(
                leading: Icon(_icon(hits[i].kind)),
                title: Text(hits[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(hits[i].kind),
                onTap: () => openSearchHit(context, hits[i]),
              ),
            ),
    );
  }
}
