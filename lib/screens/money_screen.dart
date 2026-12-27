import 'package:material_ui/material_ui.dart';

import 'expenses_screen.dart';
import 'khata_screen.dart';

import '../services/ad_service.dart';

class MoneyScreen extends StatelessWidget {
  const MoneyScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Money'),
        bottom: TabBar(
          onTap: (i) => AdService.interstitial(i == 0 ? AdSlot.expense : AdSlot.khata),
          tabs: const [
            Tab(icon: Icon(Icons.receipt_long), text: 'Expenses'),
            Tab(icon: Icon(Icons.menu_book), text: 'Khata'),
          ],
        ),
      ),
      body: const Column(
        children: [
          AdBanner(AdSlot.bannerMoney),
          Expanded(child: TabBarView(children: [ExpensesBody(), KhataBody()])),
        ],
      ),
    ),
  );
}
