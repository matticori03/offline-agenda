import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/calendar/calendar_systems.dart';
import '../../../core/models/day_sheet.dart';
import '../../../core/models/notebook.dart';
import '../../../core/models/planner.dart';
import '../../../core/models/rich_document.dart';

/// Range selection modes for exporting a planner.
enum ExportRangeMode {
  currentWeek('Settimana corrente'),
  today('Oggi'),
  specificDay('Giorno specifico'),
  selectedMonths('Mesi selezionati'),
  customRange('Intervallo personalizzato');

  const ExportRangeMode(this.labelIt);
  final String labelIt;
}

/// Number of sheets rendered per PDF page.
enum PdfSheetsPerPage {
  one('1 foglio per pagina'),
  two('2 fogli per pagina'),
  seven('7 fogli per pagina (settimana)');

  const PdfSheetsPerPage(this.labelIt);
  final String labelIt;
}

/// Configuration for generating a planner PDF or image export.
@immutable
class PdfExportConfig {
  const PdfExportConfig({
    required this.planner,
    required this.rangeMode,
    required this.anchorDate,
    this.specificDate,
    this.selectedMonths = const [],
    this.customStart,
    this.customEnd,
    this.sheetsPerPage = PdfSheetsPerPage.seven,
    this.skipEmptyPages = false,
    this.firstDayOfWeek = DateTime.monday,
    this.showTimeColumn = false,
  });

  final Planner planner;
  final ExportRangeMode rangeMode;
  final DateTime anchorDate;
  final DateTime? specificDate;
  final List<DateTime> selectedMonths;
  final DateTime? customStart;
  final DateTime? customEnd;
  final PdfSheetsPerPage sheetsPerPage;
  final bool skipEmptyPages;
  final int firstDayOfWeek;
  final bool showTimeColumn;
}

/// Single day entry resolved for PDF/image rendering.
@immutable
class ExportDayTarget {
  const ExportDayTarget({
    required this.dateKey,
    required this.headerLabel,
  });

  final String dateKey;
  final String headerLabel;
}

/// Pure helper resolving all target days & localized headers for [config].
List<ExportDayTarget> resolveExportDays(PdfExportConfig config) {
  if (config.planner.type == PlannerType.fixed) {
    final days = <ExportDayTarget>[];
    for (var i = 0; i < 7; i++) {
      final weekday = ((config.firstDayOfWeek - 1 + i) % 7) + 1;
      days.add(
        ExportDayTarget(
          dateKey: CalendarUtils.fixedWeekdayKey(weekday),
          headerLabel: CalendarUtils.weekdayName(weekday),
        ),
      );
    }
    return days;
  }

  const monthsIt = [
    'gennaio',
    'febbraio',
    'marzo',
    'aprile',
    'maggio',
    'giugno',
    'luglio',
    'agosto',
    'settembre',
    'ottobre',
    'novembre',
    'dicembre',
  ];

  String formatDateHeader(DateTime d) =>
      '${CalendarUtils.weekdayName(d.weekday)} ${d.day} ${monthsIt[d.month - 1]} ${d.year}';

  List<ExportDayTarget> rangeTargets(DateTime start, DateTime end) {
    final s = CalendarUtils.dateOnly(start);
    final e = CalendarUtils.dateOnly(end);
    final actualStart = s.isAfter(e) ? e : s;
    final actualEnd = s.isAfter(e) ? s : e;
    final out = <ExportDayTarget>[];
    var cur = actualStart;
    while (!cur.isAfter(actualEnd)) {
      out.add(
        ExportDayTarget(
          dateKey: CalendarUtils.dateKey(cur),
          headerLabel: formatDateHeader(cur),
        ),
      );
      cur = DateTime(cur.year, cur.month, cur.day + 1);
    }
    return out;
  }

  switch (config.rangeMode) {
    case ExportRangeMode.today:
      final today = CalendarUtils.dateOnly(DateTime.now());
      return [
        ExportDayTarget(
          dateKey: CalendarUtils.dateKey(today),
          headerLabel: formatDateHeader(today),
        ),
      ];
    case ExportRangeMode.specificDay:
      final target = CalendarUtils.dateOnly(config.specificDate ?? config.anchorDate);
      return [
        ExportDayTarget(
          dateKey: CalendarUtils.dateKey(target),
          headerLabel: formatDateHeader(target),
        ),
      ];
    case ExportRangeMode.currentWeek:
      final start = CalendarUtils.weekStartFor(
        config.anchorDate,
        config.firstDayOfWeek,
      );
      return rangeTargets(
        start,
        DateTime(start.year, start.month, start.day + 6),
      );
    case ExportRangeMode.selectedMonths:
      final months = config.selectedMonths.isEmpty
          ? [DateTime(config.anchorDate.year, config.anchorDate.month)]
          : (List<DateTime>.from(config.selectedMonths)
            ..sort((a, b) => (a.year * 12 + a.month).compareTo(b.year * 12 + b.month)));
      final seen = <String>{};
      final out = <ExportDayTarget>[];
      for (final m in months) {
        final daysInMonth = DateTime(m.year, m.month + 1, 0).day;
        for (var d = 1; d <= daysInMonth; d++) {
          final dt = DateTime(m.year, m.month, d);
          final key = CalendarUtils.dateKey(dt);
          if (seen.add(key)) {
            out.add(ExportDayTarget(dateKey: key, headerLabel: formatDateHeader(dt)));
          }
        }
      }
      return out;
    case ExportRangeMode.customRange:
      final s = config.customStart ?? config.anchorDate;
      final e = config.customEnd ?? s.add(const Duration(days: 6));
      return rangeTargets(s, e);
  }
}

/// Service generating smart-paginated PDFs, first-page PNG previews, and prints.
class PdfExportService {
  const PdfExportService();

  static const int _twoColumnOverflowLimit = 22;
  static const int _sevenGridOverflowLimit = 7;

  bool _isDocEmpty(SheetDocument doc) {
    return doc.lines.every(
      (l) => l.text.trim().isEmpty && !l.isEmbed && l.timeText.trim().isEmpty,
    );
  }

  List<SheetLine> _visibleExportLines(SheetDocument doc) {
    final out = <SheetLine>[];
    for (final line in doc.lines) {
      if (line.text.trim().isEmpty &&
          !line.isEmbed &&
          line.timeText.trim().isEmpty) {
        continue;
      }
      out.add(line);
    }
    return out;
  }

  pw.Widget _buildLineWidget(
    SheetLine line, {
    required bool showTimeColumn,
    double fontSize = 10,
    int? numberedIndex,
  }) {
    final textContent = line.attachmentId != null
        ? '[Allegato]'
        : line.handwritingBlockId != null
            ? '[Scrittura a mano]'
            : line.text;

    final decoration = (line.attrs.strikethrough ||
            line.listType == LineListType.checked)
        ? pw.TextDecoration.lineThrough
        : (line.attrs.underline
            ? pw.TextDecoration.underline
            : pw.TextDecoration.none);

    final style = pw.TextStyle(
      fontSize: fontSize,
      fontWeight: line.attrs.bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      fontStyle: line.attrs.italic ? pw.FontStyle.italic : pw.FontStyle.normal,
      decoration: decoration,
      color: line.listType == LineListType.checked
          ? PdfColors.grey600
          : PdfColors.grey900,
    );

    pw.Widget? marker;
    if (line.listType.isCheckbox) {
      final isChecked = line.listType == LineListType.checked;
      marker = pw.Container(
        width: 9,
        height: 9,
        margin: const pw.EdgeInsets.only(right: 5, top: 2),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.teal700, width: 1),
          color: isChecked ? PdfColors.teal700 : PdfColors.white,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(1.5)),
        ),
        child: isChecked
            ? pw.Center(
                child: pw.Text(
                  'x',
                  style: pw.TextStyle(
                    fontSize: 6.5,
                    color: PdfColors.white,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              )
            : null,
      );
    } else if (line.listType == LineListType.bullet) {
      marker = pw.Container(
        width: 4,
        height: 4,
        margin: const pw.EdgeInsets.only(right: 6, top: 4.5),
        decoration: const pw.BoxDecoration(
          color: PdfColors.grey800,
          shape: pw.BoxShape.circle,
        ),
      );
    } else if (line.listType == LineListType.numbered) {
      marker = pw.Padding(
        padding: const pw.EdgeInsets.only(right: 5),
        child: pw.Text(
          '${numberedIndex ?? 1}.',
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.grey700,
          ),
        ),
      );
    }

    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          if (showTimeColumn)
            pw.SizedBox(
              width: 34,
              child: pw.Text(
                line.timeText,
                style: pw.TextStyle(
                  fontSize: fontSize - 1,
                  color: PdfColors.grey700,
                ),
              ),
            ),
          if (marker != null) marker,
          pw.Expanded(child: pw.Text(textContent, style: style)),
        ],
      ),
    );
  }

  List<pw.Widget> _buildFullDayLines(
    SheetDocument doc, {
    required bool showTimeColumn,
    double fontSize = 10.5,
  }) {
    final visible = _visibleExportLines(doc);
    if (visible.isEmpty) {
      return [
        pw.Text(
          '(Nessun contenuto)',
          style: pw.TextStyle(
            fontSize: fontSize,
            color: PdfColors.grey500,
            fontStyle: pw.FontStyle.italic,
          ),
        ),
      ];
    }
    var numCounter = 0;
    return [
      for (final line in visible)
        _buildLineWidget(
          line,
          showTimeColumn: showTimeColumn,
          fontSize: fontSize,
          numberedIndex: line.listType == LineListType.numbered
              ? (++numCounter)
              : (numCounter = 0),
        ),
    ];
  }

  void _addFullDayMultiPage(
    pw.Document pdf, {
    required String title,
    required SheetDocument doc,
    required bool showTimeColumn,
    bool isContinuation = false,
  }) {
    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 10),
          padding: const pw.EdgeInsets.only(bottom: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.teal700, width: 1.5),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                isContinuation ? '$title (contenuto completo)' : title,
                style: pw.TextStyle(
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.teal800,
                ),
              ),
              pw.Text(
                'Pag. ${ctx.pageNumber}',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
              ),
            ],
          ),
        ),
        build: (_) => _buildFullDayLines(
          doc,
          showTimeColumn: showTimeColumn,
        ),
      ),
    );
  }

  /// Generates a smart-paginated PDF document for the configured planner export.
  Future<Uint8List> buildPlannerPdf({
    required PdfExportConfig config,
    required Map<String, DaySheet> sheetsByDateKey,
  }) async {
    final pdf = pw.Document(title: config.planner.name);
    final allTargets = resolveExportDays(config);

    SheetDocument docFor(String dateKey) {
      final s = sheetsByDateKey[dateKey];
      if (s == null) return SheetDocument.empty();
      return SheetDocument.fromDeltaJson(
        s.deltaJson,
        fallbackPlainText: s.plainText,
        fallbackTimes: s.timeColumnLines,
      );
    }

    var pageAdded = false;

    switch (config.sheetsPerPage) {
      case PdfSheetsPerPage.one:
        for (final target in allTargets) {
          final doc = docFor(target.dateKey);
          if (config.skipEmptyPages && _isDocEmpty(doc)) continue;
          _addFullDayMultiPage(
            pdf,
            title: '${config.planner.name} - ${target.headerLabel}',
            doc: doc,
            showTimeColumn: config.showTimeColumn,
          );
          pageAdded = true;
        }
      case PdfSheetsPerPage.two:
        final filtered = config.skipEmptyPages
            ? allTargets.where((t) => !_isDocEmpty(docFor(t.dateKey))).toList()
            : allTargets;
        for (var i = 0; i < filtered.length; i += 2) {
          final left = filtered[i];
          final right = (i + 1 < filtered.length) ? filtered[i + 1] : null;
          final leftDoc = docFor(left.dateKey);
          final rightDoc = right != null ? docFor(right.dateKey) : null;

          final leftVisible = _visibleExportLines(leftDoc);
          final rightVisible =
              rightDoc != null ? _visibleExportLines(rightDoc) : const <SheetLine>[];

          pw.Widget buildCol(ExportDayTarget target, List<SheetLine> lines) {
            final truncated = lines.length > _twoColumnOverflowLimit;
            final preview = truncated
                ? lines.take(_twoColumnOverflowLimit).toList()
                : lines;
            return pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey400, width: 0.8),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.only(bottom: 5),
                    margin: const pw.EdgeInsets.only(bottom: 6),
                    decoration: const pw.BoxDecoration(
                      border: pw.Border(
                        bottom: pw.BorderSide(color: PdfColors.teal700, width: 1.2),
                      ),
                    ),
                    child: pw.Text(
                      target.headerLabel,
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.teal800,
                      ),
                    ),
                  ),
                  if (preview.isEmpty)
                    pw.Text(
                      '(Vuoto)',
                      style: const pw.TextStyle(
                        fontSize: 9.5,
                        color: PdfColors.grey500,
                      ),
                    )
                  else
                    for (final l in preview)
                      _buildLineWidget(
                        l,
                        showTimeColumn: config.showTimeColumn,
                        fontSize: 9.5,
                      ),
                  if (truncated)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(top: 6),
                      child: pw.Text(
                        '... continua nella pagina successiva (${lines.length - preview.length} righe)',
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          color: PdfColors.teal700,
                          fontStyle: pw.FontStyle.italic,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }

          pdf.addPage(
            pw.Page(
              pageFormat: PdfPageFormat.a4.landscape,
              margin: const pw.EdgeInsets.all(22),
              build: (_) => pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    config.planner.name,
                    style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey800,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Expanded(
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [
                        pw.Expanded(child: buildCol(left, leftVisible)),
                        pw.SizedBox(width: 12),
                        pw.Expanded(
                          child: right != null
                              ? buildCol(right, rightVisible)
                              : pw.SizedBox(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
          pageAdded = true;

          // Continuation pages immediately follow if either column overflowed.
          if (leftVisible.length > _twoColumnOverflowLimit) {
            _addFullDayMultiPage(
              pdf,
              title: '${config.planner.name} - ${left.headerLabel}',
              doc: leftDoc,
              showTimeColumn: config.showTimeColumn,
              isContinuation: true,
            );
          }
          if (right != null &&
              rightDoc != null &&
              rightVisible.length > _twoColumnOverflowLimit) {
            _addFullDayMultiPage(
              pdf,
              title: '${config.planner.name} - ${right.headerLabel}',
              doc: rightDoc,
              showTimeColumn: config.showTimeColumn,
              isContinuation: true,
            );
          }
        }
      case PdfSheetsPerPage.seven:
        for (var i = 0; i < allTargets.length; i += 7) {
          final weekTargets = allTargets.sublist(
            i,
            (i + 7 <= allTargets.length) ? i + 7 : allTargets.length,
          );
          final weekDocs = [for (final t in weekTargets) docFor(t.dateKey)];
          if (config.skipEmptyPages && weekDocs.every(_isDocEmpty)) {
            continue;
          }

          final overflowingDays = <(ExportDayTarget, SheetDocument)>[];
          final cellWidgets = <pw.Widget>[];
          for (var j = 0; j < weekTargets.length; j++) {
            final t = weekTargets[j];
            final doc = weekDocs[j];
            final visible = _visibleExportLines(doc);
            final overflow = visible.length > _sevenGridOverflowLimit;
            if (overflow) {
              overflowingDays.add((t, doc));
            }
            final preview = overflow
                ? visible.take(_sevenGridOverflowLimit).toList()
                : visible;
            cellWidgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.all(6),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400, width: 0.7),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: double.infinity,
                      padding: const pw.EdgeInsets.only(bottom: 3),
                      margin: const pw.EdgeInsets.only(bottom: 4),
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(
                          bottom: pw.BorderSide(color: PdfColors.teal700, width: 1),
                        ),
                      ),
                      child: pw.Text(
                        t.headerLabel,
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.teal800,
                        ),
                        maxLines: 1,
                      ),
                    ),
                    for (final l in preview)
                      _buildLineWidget(
                        l,
                        showTimeColumn: config.showTimeColumn,
                        fontSize: 8,
                      ),
                    if (overflow)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 3),
                        child: pw.Text(
                          '+${visible.length - preview.length} righe (pag. successiva)',
                          style: pw.TextStyle(
                            fontSize: 7.2,
                            color: PdfColors.teal700,
                            fontStyle: pw.FontStyle.italic,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }

          final topRow = cellWidgets.take(4).toList();
          final bottomRow = cellWidgets.skip(4).toList();

          pdf.addPage(
            pw.Page(
              pageFormat: PdfPageFormat.a4.landscape,
              margin: const pw.EdgeInsets.all(18),
              build: (_) => pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '${config.planner.name} - ${weekTargets.first.headerLabel} -> ${weekTargets.last.headerLabel}',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey800,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Expanded(
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                      children: [
                        for (var k = 0; k < topRow.length; k++) ...[
                          if (k > 0) pw.SizedBox(width: 6),
                          pw.Expanded(child: topRow[k]),
                        ],
                      ],
                    ),
                  ),
                  if (bottomRow.isNotEmpty) ...[
                    pw.SizedBox(height: 6),
                    pw.Expanded(
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                        children: [
                          for (var k = 0; k < 4; k++) ...[
                            if (k > 0) pw.SizedBox(width: 6),
                            pw.Expanded(
                              child: k < bottomRow.length
                                  ? bottomRow[k]
                                  : pw.SizedBox(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
          pageAdded = true;

          // Print full contents of any overflowing days immediately after the week page.
          for (final (target, doc) in overflowingDays) {
            _addFullDayMultiPage(
              pdf,
              title: '${config.planner.name} - ${target.headerLabel}',
              doc: doc,
              showTimeColumn: config.showTimeColumn,
              isContinuation: true,
            );
          }
        }
    }

    if (!pageAdded) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (_) => pw.Center(
            child: pw.Text(
              'Nessun contenuto nel periodo selezionato',
              style: const pw.TextStyle(fontSize: 14, color: PdfColors.grey700),
            ),
          ),
        ),
      );
    }

    return pdf.save();
  }

  /// Exports a standalone [Note] as a multi-page PDF.
  Future<Uint8List> buildNotePdf(Note note) async {
    final pdf = pw.Document(title: note.title);
    final doc = SheetDocument.fromDeltaJson(
      note.deltaJson,
      fallbackPlainText: note.plainText,
    );
    _addFullDayMultiPage(
      pdf,
      title: note.title,
      doc: doc,
      showTimeColumn: false,
    );
    return pdf.save();
  }

  /// Rasterizes page 0 of [pdfBytes] into a PNG image for quick sharing.
  Future<Uint8List?> renderFirstPagePng(Uint8List pdfBytes) async {
    await for (final page in Printing.raster(pdfBytes, pages: [0], dpi: 180)) {
      return page.toPng();
    }
    return null;
  }

  /// Launches the OS native print preview / network printer flow.
  Future<void> printPdf(Uint8List pdfBytes, {required String jobName}) async {
    await Printing.layoutPdf(
      name: jobName,
      onLayout: (_) async => pdfBytes,
    );
  }

  /// Writes [bytes] to temp directory and opens the OS share sheet.
  Future<void> shareBytes(
    Uint8List bytes, {
    required String fileName,
    required String mimeType,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: mimeType)]),
    );
  }
}
