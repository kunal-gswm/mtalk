import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_talks/app.dart';
import 'package:money_talks/core/database/app_database.dart';
import 'package:money_talks/core/database/database_provider.dart';

void main() {
  testWidgets('App renders 5-tab navigation shell and navigates across tabs', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MoneyTalksApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Default route is Market (empty state with honest messaging).
    expect(find.text('MoneyTalks'), findsOneWidget);
    expect(find.text('No Synced EOD Data Yet'), findsOneWidget);

    // Navigate to Sectors.
    await tester.tap(find.text('Sectors'));
    await tester.pumpAndSettle();
    expect(find.text('No Sector Data Available'), findsOneWidget);

    // Navigate to Discover (real SQLite-backed Screener empty state).
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    expect(find.text('No Matching Companies'), findsOneWidget);

    // Navigate to News (real SQLite-backed News & Filings empty state).
    await tester.tap(find.text('News'));
    await tester.pumpAndSettle();
    expect(find.text('No News or Filings Stored'), findsOneWidget);

    // Navigate to Saved (real SQLite-backed Watchlists empty state).
    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(find.text('No Watchlists Created'), findsOneWidget);
  });
}
