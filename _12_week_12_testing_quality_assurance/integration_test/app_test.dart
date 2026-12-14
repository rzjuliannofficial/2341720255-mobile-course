import 'package:_12_week_12_testing_quality_assurance/features/notes/data/datasources/database_helper.dart';
import 'package:_12_week_12_testing_quality_assurance/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  tearDownAll(() async {
    await closeNotesDb();
  });

  testWidgets('E2E flow: add note -> search -> reset -> delete -> tabs', (
    tester,
  ) async {
    app.main();
    await tester.pumpAndSettle();

    // 1. Add a new note through the FAB and modal dialog
    const e2eTitle = 'E2E Integration Note W12';
    await tester.tap(find.byKey(const Key('add-note-fab')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('note-title-field')), e2eTitle);
    await tester.enterText(
      find.byKey(const Key('note-body-field')),
      'Verifikasi end-to-end seluruh tab aplikasi.',
    );
    await tester.tap(find.byKey(const Key('save-note-button')));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.text(e2eTitle), findsOneWidget);

    // 2. Filter matching note, then trigger empty search + Reset
    await tester.enterText(
      find.byKey(const Key('notes-search-field')),
      'Integration Note W12',
    );
    await tester.pumpAndSettle();
    expect(find.text(e2eTitle), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('notes-search-field')),
      'zzzz-no-match',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reset-search-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('reset-search-button')));
    await tester.pumpAndSettle();
    expect(find.text(e2eTitle), findsOneWidget);

    // 3. Delete newly added E2E note so local DB stays clean after test
    final deleteButtons = find.byTooltip('Hapus Catatan');
    expect(deleteButtons, findsWidgets);
    await tester.tap(deleteButtons.first);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('confirm-delete-button')));
    await tester.pumpAndSettle(const Duration(seconds: 4));
    expect(find.text(e2eTitle), findsNothing);

    // 4. Switch to Pengumuman tab and filter by Akademik
    await tester.tap(find.text('Pengumuman'));
    await tester.pumpAndSettle();
    expect(find.text('Pengumuman Kampus'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'Akademik'));
    await tester.pumpAndSettle();

    // 5. Switch to Asisten AI tab and verify offline fallback reply works
    await tester.tap(find.text('Asisten AI'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('ai-prompt-field')),
      'Ringkas jadwal kuliah minggu 12',
    );
    await tester.tap(find.byKey(const Key('ai-send-button')));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(
      find.textContaining('Ringkas jadwal kuliah minggu 12'),
      findsOneWidget,
    );

    // 6. Switch to QA & Audit tab
    await tester.tap(find.text('QA & Audit'));
    await tester.pumpAndSettle();
    expect(find.text('QA & Test Strategy Audit'), findsOneWidget);
  });
}
