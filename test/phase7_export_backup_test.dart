import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weekly_planner/core/models/day_sheet.dart';
import 'package:weekly_planner/core/models/notebook.dart';
import 'package:weekly_planner/core/models/planner.dart';
import 'package:weekly_planner/core/models/reminder.dart';
import 'package:weekly_planner/core/models/rich_document.dart';
import 'package:weekly_planner/data/storage/planner_repository.dart';
import 'package:weekly_planner/features/backup/services/backup_service.dart';
import 'package:weekly_planner/features/export/services/pdf_export_service.dart';
import 'package:weekly_planner/features/planner/state/planner_providers.dart';
import 'package:weekly_planner/features/security/presentation/app_lock_gate.dart';
import 'package:weekly_planner/features/security/services/biometric_auth_service.dart';

void main() {
  group('PdfExportService smart pagination', () {
    const service = PdfExportService();

    test('builds valid PDF bytes for 1, 2, and 7 sheets per page with overflow & skipEmptyPages', () async {
      final now = DateTime(2026, 12, 16);
      final planner = Planner(
        id: 'p1',
        name: 'Studio',
        type: PlannerType.weekly,
        sortOrder: 0,
        createdAt: now,
        updatedAt: now,
      );

      final longDoc = SheetDocument(
        lines: [
          for (var i = 1; i <= 30; i++)
            SheetLine(
              text: 'Attività importante numero $i',
              listType: i.isEven ? LineListType.checked : LineListType.unchecked,
              timeText: '09:00',
            ),
        ],
      );

      final sheets = {
        '2026-12-16': DaySheet(
          id: 'p1::2026-12-16',
          plannerId: 'p1',
          dateKey: '2026-12-16',
          plainText: longDoc.toPlainText(),
          deltaJson: longDoc.toDeltaJson(),
          timeColumnLines: longDoc.toTimeColumnLines(),
          updatedAt: now,
        ),
      };

      bool isValidPdf(Uint8List bytes) =>
          bytes.length > 100 && ascii.decode(bytes.sublist(0, 5)) == '%PDF-';

      final pdfOne = await service.buildPlannerPdf(
        config: PdfExportConfig(
          planner: planner,
          rangeMode: ExportRangeMode.currentWeek,
          anchorDate: now,
          sheetsPerPage: PdfSheetsPerPage.one,
          skipEmptyPages: true,
        ),
        sheetsByDateKey: sheets,
      );
      expect(isValidPdf(pdfOne), isTrue);

      final pdfTwo = await service.buildPlannerPdf(
        config: PdfExportConfig(
          planner: planner,
          rangeMode: ExportRangeMode.currentWeek,
          anchorDate: now,
          sheetsPerPage: PdfSheetsPerPage.two,
          skipEmptyPages: false,
          showTimeColumn: true,
        ),
        sheetsByDateKey: sheets,
      );
      expect(isValidPdf(pdfTwo), isTrue);

      final pdfSeven = await service.buildPlannerPdf(
        config: PdfExportConfig(
          planner: planner,
          rangeMode: ExportRangeMode.currentWeek,
          anchorDate: now,
          sheetsPerPage: PdfSheetsPerPage.seven,
          skipEmptyPages: true,
        ),
        sheetsByDateKey: sheets,
      );
      expect(isValidPdf(pdfSeven), isTrue);

      final notePdf = await service.buildNotePdf(
        Note(
          id: 'n1',
          notebookId: 'nb1',
          title: 'Appunti Fase 7',
          plainText: 'Prima riga\nSeconda riga',
          deltaJson: SheetDocument.fromDeltaJson(
            null,
            fallbackPlainText: 'Prima riga\nSeconda riga',
          ).toDeltaJson(),
          createdAt: now,
          updatedAt: now,
        ),
      );
      expect(isValidPdf(notePdf), isTrue);
    });
  });

  group('BackupService ZIP/JSON & AES password encryption', () {
    test('roundtrips readable JSON, compact ZIP, password-protected AES ZIP, and restorePreferences flag', () async {
      final repo = PlannerRepository(InMemoryPlannerStorage());
      final boot = await repo.bootstrap();
      final plannerId = boot.planners.first.id;
      final now = DateTime(2026, 12, 16, 10, 0);

      await repo.saveSettings(
        boot.settings.copyWith(appColorValue: 0xFFE91E63, fontSize: 18.0),
      );
      await repo.saveSheet(
        DaySheet(
          id: '$plannerId::2026-12-16',
          plannerId: plannerId,
          dateKey: '2026-12-16',
          plainText: 'Backup importante',
          updatedAt: now,
        ),
      );
      await repo.saveNotebooks([
        Notebook(
          id: 'nb1',
          name: 'Archivio',
          sortOrder: 0,
          createdAt: now,
          updatedAt: now,
        ),
      ]);
      await repo.saveNote(
        Note(
          id: 'note1',
          notebookId: 'nb1',
          title: 'Codice segreto',
          plainText: 'Contenuto protetto',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await repo.saveReminder(
        Reminder(
          id: 'rem1',
          notificationId: 77,
          title: 'Ricordami',
          scheduledAt: now,
          createdAt: now,
          updatedAt: now,
        ),
      );

      final service = BackupService(repo);

      // 1. Readable JSON
      final jsonExport = await service.createBackup(
        format: BackupFormat.readableJson,
      );
      expect(jsonExport.fileName.endsWith('.json'), isTrue);
      final jsonInspect = service.inspectBackupBytes(jsonExport.bytes);
      expect(jsonInspect.isSuccess, isTrue);
      expect(jsonInspect.snapshot!.notes.first.title, 'Codice segreto');

      // 2. Password-protected AES ZIP
      final zipExport = await service.createBackup(
        format: BackupFormat.compact,
        password: 'SuperPassword123!',
      );
      expect(zipExport.fileName.endsWith('.zip'), isTrue);

      final missingPass = service.inspectBackupBytes(zipExport.bytes);
      expect(missingPass.needsPassword, isTrue);
      expect(missingPass.invalidPassword, isFalse);

      final wrongPass = service.inspectBackupBytes(
        zipExport.bytes,
        password: 'WrongPassword',
      );
      expect(wrongPass.needsPassword, isTrue);
      expect(wrongPass.invalidPassword, isTrue);

      final rightPass = service.inspectBackupBytes(
        zipExport.bytes,
        password: 'SuperPassword123!',
      );
      expect(rightPass.isSuccess, isTrue);
      expect(rightPass.snapshot!.sheets.length, 1);
      expect(rightPass.snapshot!.reminders.length, 1);

      // 3. Restore into a fresh repository respecting restorePreferences
      final targetRepo = PlannerRepository(InMemoryPlannerStorage());
      final targetBoot = await targetRepo.bootstrap();
      await targetRepo.saveSettings(
        targetBoot.settings.copyWith(appColorValue: 0xFF123456),
      );
      final targetService = BackupService(targetRepo);

      await targetService.restoreSnapshot(
        rightPass.snapshot!,
        restorePreferences: false,
      );
      expect((await targetRepo.loadSettings()).appColorValue, 0xFF123456);
      expect((await targetRepo.loadNotes()).first.title, 'Codice segreto');

      await targetService.restoreSnapshot(
        rightPass.snapshot!,
        restorePreferences: true,
      );
      expect((await targetRepo.loadSettings()).appColorValue, 0xFFE91E63);
      expect((await targetRepo.loadSettings()).fontSize, 18.0);
    });
  });

  group('AppLockGate biometric / PIN security', () {
    testWidgets('locks content when enabled and unlocks after FakeBiometricAuthService succeeds', (tester) async {
      final repo = PlannerRepository(InMemoryPlannerStorage());
      final boot = await repo.bootstrap();
      final lockedSettings = boot.settings.copyWith(biometricLockEnabled: true);
      final fakeBio = FakeBiometricAuthService(
        supported: true,
        shouldAuthenticate: false,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            repositoryProvider.overrideWithValue(repo),
            bootstrapDataProvider.overrideWithValue(
              BootstrapData(planners: boot.planners, settings: lockedSettings),
            ),
            biometricAuthServiceProvider.overrideWithValue(fakeBio),
          ],
          child: const MaterialApp(
            home: AppLockGate(
              child: Scaffold(body: Center(child: Text('Contenuto sbloccato'))),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially failed auth keeps lock screen visible
      expect(find.text('Planner Settimanale protetto'), findsOneWidget);
      expect(find.text('Contenuto sbloccato'), findsNothing);

      // Now grant authentication and tap button
      fakeBio.shouldAuthenticate = true;
      await tester.tap(find.text('Sblocca con impronta o PIN'));
      await tester.pumpAndSettle();

      expect(find.text('Contenuto sbloccato'), findsOneWidget);
      expect(find.text('Planner Settimanale protetto'), findsNothing);
    });
  });
}
