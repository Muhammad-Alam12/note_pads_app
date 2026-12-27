import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../services/ad_service.dart';
import '../utils/format.dart';
import '../utils/markdown.dart';
import '../utils/templates.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'doc_editor.dart';
import 'nav.dart';

IconData templateIcon(String key) => switch (key) {
  'meeting' => Icons.groups,
  'lecture' => Icons.school,
  'project' => Icons.rocket_launch,
  'journal' => Icons.auto_stories,
  'planner' => Icons.calendar_view_week,
  'invoice' => Icons.request_quote,
  'letter' => Icons.mail_outline,
  'resume' => Icons.badge,
  'recipe' => Icons.restaurant,
  'book' => Icons.menu_book,
  'shopping' => Icons.shopping_cart,
  _ => Icons.note_add,
};

Future<void> showTemplatePicker(BuildContext context) async {
  final t = await showModalBottomSheet<DocTemplate>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      builder: (ctx, sc) => Column(
        children: [
          Text('New document', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 8),
          Expanded(
            child: GridView.count(
              controller: sc,
              crossAxisCount: 2,
              padding: const EdgeInsets.all(12),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.35,
              children: [
                for (final t in docTemplates)
                  Card(
                    margin: EdgeInsets.zero,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        await AdService.interstitial(AdSlot.newDocument);
                        if (ctx.mounted) Navigator.pop(ctx, t);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(templateIcon(t.icon), color: Theme.of(ctx).colorScheme.primary),
                            const Spacer(),
                            Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(
                              t.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
  if (t == null || !context.mounted) return;
  final store = context.read<AppStore>();
  final (title, body) = t.split(DateTime.now());
  final doc = store.createDoc(title: title, content: body);
  await push(context, DocEditor(doc: doc));
}

class DocsScreen extends StatefulWidget {
  const DocsScreen({super.key});

  @override
  State<DocsScreen> createState() => _DocsScreenState();
}

class _DocsScreenState extends State<DocsScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cs = Theme.of(context).colorScheme;
    final docs =
        store.docs
            .where((d) => _q.isEmpty || d.title.toLowerCase().contains(_q) || d.content.toLowerCase().contains(_q))
            .toList()
          ..sort((a, b) => b.updated.compareTo(a.updated));
    return Scaffold(
      appBar: AppBar(title: const Text('Documents')),
      body: Column(
        children: [
          const AdBanner(AdSlot.bannerDocs),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search documents',
                isDense: true,
              ),
              onChanged: (v) => setState(() => _q = v.toLowerCase()),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final t in docTemplates.skip(1).take(6))
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      avatar: Icon(templateIcon(t.icon), size: 18),
                      label: Text(t.name),
                      onPressed: () async {
                        final (title, body) = t.split(DateTime.now());
                        final d = store.createDoc(title: title, content: body);
                        await push(context, DocEditor(doc: d));
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: docs.isEmpty
                ? const EmptyState(
                    icon: Icons.description_outlined,
                    title: 'No documents yet',
                    subtitle: 'Write letters, reports, CVs, invoices and meeting minutes — then print or export as PDF / Word.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                    itemCount: docs.length,
                    itemBuilder: (_, i) {
                      final d = docs[i];
                      return PaperCard(
                        spine: const Color(0xFF3A7FA0),
                        padding: EdgeInsets.zero,
                        margin: const EdgeInsets.symmetric(vertical: 5),
                        child: ListTile(
                          contentPadding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
                          leading: Container(
                            width: 44,
                            height: 56,
                            decoration: BoxDecoration(
                              color: cs.primaryContainer.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: cs.outlineVariant),
                            ),
                            child: Icon(Icons.article, color: cs.primary),
                          ),
                          title: Text(
                            d.title.isEmpty ? 'Untitled document' : d.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${markdownToPlain(d.content).replaceAll('\n', ' ').trim()}\n${relative(d.updated)} · ${d.wordCount} words',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          isThreeLine: true,
                          onTap: () => push(context, DocEditor(doc: d)),
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) async {
                              if (v == 'dup') {
                                store.createDoc(title: '${d.title} (copy)', content: d.content);
                              } else if (v == 'rename') {
                                final t = await promptText(context, 'Rename', initial: d.title);
                                if (t != null) {
                                  d.title = t;
                                  store.saveDoc(d);
                                }
                              } else if (v == 'del') {
                                if (await confirm(context, 'Delete document?', 'This cannot be undone.')) {
                                  store.deleteDoc(d);
                                }
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'rename', child: Text('Rename')),
                              PopupMenuItem(value: 'dup', child: Text('Duplicate')),
                              PopupMenuItem(value: 'del', child: Text('Delete')),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => showTemplatePicker(context),
        icon: const Icon(Icons.add),
        label: const Text('New document'),
      ),
    );
  }
}
