import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_planner/core/models/home_widget_config.dart';
import 'package:weekly_planner/data/storage/planner_repository.dart';
import 'package:weekly_planner/features/planner/presentation/widgets/formatting_toolbar.dart';
import 'package:weekly_planner/features/planner/state/planner_providers.dart';
import 'package:weekly_planner/features/reminders/services/reminder_scheduler.dart';
import 'package:weekly_planner/features/reminders/state/reminders_providers.dart';
import 'package:weekly_planner/features/settings/presentation/settings_screen.dart';
import 'package:weekly_planner/features/widgets_config/services/home_widget_sync_service.dart';
import 'package:weekly_planner/main.dart';

void main() {
  testWidgets(
      'App renders rich sheets, shows formatting toolbar on focus, and opens Phase 2 settings',
      (tester) async {
    final repo = PlannerRepository(InMemoryPlannerStorage());
    final boot = await repo.bootstrap();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          bootstrapDataProvider.overrideWithValue(
            BootstrapData(planners: boot.planners, settings: boot.settings),
          ),
        ],
        child: const WeeklyPlannerApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Principale'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(7));

    // Focus first sheet line -> formatting toolbar appears with Phase 2 & 3 tools
    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.format_bold), findsOneWidget);
    expect(find.byIcon(Icons.check_box_outlined), findsOneWidget);

    // Toggle checkbox list on focused line
    await tester.tap(find.byIcon(Icons.check_box_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsOneWidget);

    // Scroll formatting toolbar horizontally to verify Phase 3 tools
    final toolbarScrollable = find.descendant(
      of: find.byType(FormattingToolbar),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.byIcon(Icons.attach_file),
      120,
      scrollable: toolbarScrollable,
    );
    expect(find.byIcon(Icons.attach_file), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byIcon(Icons.draw_outlined),
      120,
      scrollable: toolbarScrollable,
    );
    expect(find.byIcon(Icons.draw_outlined), findsOneWidget);

    // Open overflow menu -> Phase 4 & Impostazioni entries visible
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    expect(find.text('Foto e file'), findsOneWidget);
    expect(find.text('Cerca'), findsOneWidget);
    expect(find.text('Copia'), findsOneWidget);
    expect(find.text('Sposta attività non completate'), findsOneWidget);
    expect(find.text('Ripeti testo'), findsOneWidget);
    expect(find.text('Cancella fogli'), findsOneWidget);

    await tester.tap(find.text('Cerca'));
    await tester.pumpAndSettle();
    expect(
      find.text('Cerca nei fogli, foto e calligrafia…'),
      findsOneWidget,
    );
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Impostazioni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Impostazioni'));
    await tester.pumpAndSettle();

    final settingsScrollable = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('Personalizza le caselle di controllo'),
      120,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Personalizza le caselle di controllo'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Impostazioni barra degli strumenti'),
      120,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Impostazioni barra degli strumenti'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text("Configura il campo dell'ora"),
      120,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text("Configura il campo dell'ora"), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Scrittura a mano e allegati'),
      120,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Scrittura a mano e allegati'), findsOneWidget);
  });

  testWidgets('Phase 5: Blocchi note screen creates note and InterfaceSettings exposes 2-column toggle',
      (tester) async {
    final repo = PlannerRepository(InMemoryPlannerStorage());
    final boot = await repo.bootstrap();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          bootstrapDataProvider.overrideWithValue(
            BootstrapData(planners: boot.planners, settings: boot.settings),
          ),
        ],
        child: const WeeklyPlannerApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Open Blocchi note from overflow menu and create a note
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Blocchi note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Blocchi note'));
    await tester.pumpAndSettle();

    expect(find.text('Blocco note'), findsOneWidget);
    await tester.tap(find.byTooltip('Nuova nota'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Titolo della nota'),
      'Lista spesa',
    );
    await tester.tap(find.text('Crea'));
    await tester.pumpAndSettle();

    expect(find.text('Lista spesa'), findsWidgets);

    // Go back from NoteEditorScreen (narrow viewport 800x600 is >= 720 -> 2-column mode!)
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // Open Settings -> Personalizza fogli e layout -> verify 2-column note setting
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Impostazioni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Impostazioni'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Personalizza fogli e layout'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text("Apri la nota accanto all'elenco"),
      200,
    );
    expect(find.text("Apri la nota accanto all'elenco"), findsOneWidget);
  });

  testWidgets('Phase 6: Reminders screen creates reminder and custom recurrence option',
      (tester) async {
    final repo = PlannerRepository(InMemoryPlannerStorage());
    final boot = await repo.bootstrap();
    final scheduler = InMemoryReminderScheduler();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          bootstrapDataProvider.overrideWithValue(
            BootstrapData(planners: boot.planners, settings: boot.settings),
          ),
          reminderSchedulerProvider.overrideWithValue(scheduler),
        ],
        child: const WeeklyPlannerApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Open Promemoria e sveglie from overflow menu
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Promemoria e sveglie'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Promemoria e sveglie'));
    await tester.pumpAndSettle();

    expect(find.text('Promemoria e sveglie'), findsOneWidget);

    // Add a custom recurrence option ("Ogni 3 giorni")
    await tester.tap(find.byTooltip('Opzioni di ripetizione'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aggiungi'));
    await tester.pumpAndSettle();
    expect(find.text('Ogni 3 giorni'), findsOneWidget);

    // Go back to RemindersScreen and create a reminder
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Nuovo promemoria'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Titolo'),
      'Controllo caldaia',
    );
    await tester.tap(find.text('Sveglia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();

    expect(find.text('Controllo caldaia'), findsOneWidget);
    expect(scheduler.scheduled.values.any((r) => r.title == 'Controllo caldaia'), isTrue);
  });

  testWidgets('Phase 7: Settings exposes Export PDF, Backup locale, and Biometric lock',
      (tester) async {
    final repo = PlannerRepository(InMemoryPlannerStorage());
    final boot = await repo.bootstrap();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          bootstrapDataProvider.overrideWithValue(
            BootstrapData(planners: boot.planners, settings: boot.settings),
          ),
        ],
        child: const WeeklyPlannerApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Impostazioni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Impostazioni'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Esporta PDF / Immagine e Stampa'),
      200,
    );
    expect(find.text('Esporta PDF / Immagine e Stampa'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Backup e ripristino locale'),
      200,
    );
    expect(find.text('Backup e ripristino locale'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Blocco app con biometria / PIN'),
      200,
    );
    expect(find.text('Blocco app con biometria / PIN'), findsOneWidget);

    await tester.tap(find.text('Backup e ripristino locale'));
    await tester.pumpAndSettle();
    expect(find.text('Esporta e condividi backup'), findsOneWidget);
  });

  testWidgets('Phase 8: HomeWidgetsSettingsScreen lists 4 formats and syncs custom widget config',
      (tester) async {
    final repo = PlannerRepository(InMemoryPlannerStorage());
    final boot = await repo.bootstrap();
    final bridge = InMemoryHomeWidgetBridge(
      installed: const [
        InstalledHomeWidget(appWidgetId: 7, format: HomeWidgetFormat.week),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          bootstrapDataProvider.overrideWithValue(
            BootstrapData(planners: boot.planners, settings: boot.settings),
          ),
          homeWidgetBridgeProvider.overrideWithValue(bridge),
        ],
        child: const WeeklyPlannerApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Impostazioni'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Impostazioni'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Widget schermata Home'),
      120,
      scrollable: find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Widget schermata Home'));
    await tester.pumpAndSettle();

    expect(find.text('Settimana'), findsOneWidget);
    expect(find.text('Giorno (piccolo)'), findsOneWidget);
    expect(find.text('Giorno (largo)'), findsOneWidget);
    expect(find.text('Giorno (grande)'), findsOneWidget);
    expect(find.text('Settimana (#7)'), findsOneWidget);

    await tester.tap(find.text('Settimana (#7)'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();

    expect(bridge.syncCount, greaterThanOrEqualTo(1));
    expect((await repo.loadSettings()).widgetConfigs.containsKey(7), isTrue);
  });
}
