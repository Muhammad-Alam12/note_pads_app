import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../utils/format.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'nav.dart';
import 'sheet_editor.dart';

class SheetsScreen extends StatelessWidget {
  const SheetsScreen({super.key});

  static const _starters = <String, Map<String, String>>{
    'Blank sheet': {},
    'Monthly budget': {
      'A1': 'Item',
      'B1': 'Budget',
      'C1': 'Actual',
      'D1': 'Difference',
      'A2': 'Rent',
      'B2': '30000',
      'C2': '30000',
      'D2': '=B2-C2',
      'A3': 'Groceries',
      'B3': '15000',
      'C3': '12500',
      'D3': '=B3-C3',
      'A4': 'Bills',
      'B4': '8000',
      'C4': '9100',
      'D4': '=B4-C4',
      'A5': 'Transport',
      'B5': '6000',
      'C5': '5200',
      'D5': '=B5-C5',
      'A7': 'Total',
      'B7': '=SUM(B2:B5)',
      'C7': '=SUM(C2:C5)',
      'D7': '=SUM(D2:D5)',
    },
    'Marks sheet': {
      'A1': 'Student',
      'B1': 'Maths',
      'C1': 'English',
      'D1': 'Science',
      'E1': 'Total',
      'F1': 'Average',
      'A2': 'Ali',
      'B2': '85',
      'C2': '78',
      'D2': '90',
      'E2': '=SUM(B2:D2)',
      'F2': '=ROUND(AVG(B2:D2),1)',
      'A3': 'Sara',
      'B3': '92',
      'C3': '88',
      'D3': '81',
      'E3': '=SUM(B3:D3)',
      'F3': '=ROUND(AVG(B3:D3),1)',
    },
    'Inventory': {
      'A1': 'Product',
      'B1': 'Qty',
      'C1': 'Unit price',
      'D1': 'Value',
      'A2': 'Item 1',
      'B2': '10',
      'C2': '250',
      'D2': '=B2*C2',
      'A3': 'Item 2',
      'B3': '4',
      'C3': '1200',
      'D3': '=B3*C3',
      'A5': 'Total',
      'D5': '=SUM(D2:D3)',
    },
    'Attendance': {
      'A1': 'Name',
      'B1': 'Mon',
      'C1': 'Tue',
      'D1': 'Wed',
      'E1': 'Thu',
      'F1': 'Fri',
      'G1': 'Days present',
      'A2': 'Name 1',
      'B2': '1',
      'C2': '1',
      'D2': '0',
      'E2': '1',
      'F2': '1',
      'G2': '=SUM(B2:F2)',
    },
  };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final sheets = [...store.sheets]..sort((a, b) => b.updated.compareTo(a.updated));
    return Scaffold(
      appBar: AppBar(title: const Text('Sheets')),
      body: sheets.isEmpty
          ? const EmptyState(
              icon: Icons.table_chart_outlined,
              title: 'No sheets yet',
              subtitle: 'Excel-style tables with formulas like =SUM(B2:B9). Export to .xlsx, CSV or PDF.',
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
              itemCount: sheets.length,
              itemBuilder: (_, i) {
                final s = sheets[i];
                final filled = s.cells.values.where((v) => v.trim().isNotEmpty).length;
                return PaperCard(
                  spine: const Color(0xFF2F6F6A),
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.grid_on)),
                    title: Text(
                      s.title.isEmpty ? 'Untitled sheet' : s.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text('$filled cells · ${relative(s.updated)}'),
                    onTap: () => push(context, SheetEditor(sheet: s)),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        if (await confirm(context, 'Delete sheet?', 'This cannot be undone.')) store.deleteSheet(s);
                      },
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        icon: const Icon(Icons.add),
        label: const Text('New sheet'),
        onPressed: () async {
          final pick = await showModalBottomSheet<String>(
            context: context,
            showDragHandle: true,
            builder: (ctx) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final k in _starters.keys)
                    ListTile(
                      leading: Icon(k == 'Blank sheet' ? Icons.add_box_outlined : Icons.table_view),
                      title: Text(k),
                      onTap: () => Navigator.pop(ctx, k),
                    ),
                ],
              ),
            ),
          );
          if (pick == null || !context.mounted) return;
          final s = store.createSheet(title: pick == 'Blank sheet' ? '' : pick);
          s.cells.addAll(_starters[pick]!);
          store.saveSheet(s);
          await push(context, SheetEditor(sheet: s));
        },
      ),
    );
  }
}
