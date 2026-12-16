import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/models/day_sheet.dart';
import '../../planner/state/planner_providers.dart';
import '../services/pdf_export_service.dart';

/// UI to configure range, layout, empty-page skipping, PDF/Image share & print.
class ExportPdfScreen extends ConsumerStatefulWidget {
  const ExportPdfScreen({super.key});

  @override
  ConsumerState<ExportPdfScreen> createState() => _ExportPdfScreenState();
}

class _ExportPdfScreenState extends ConsumerState<ExportPdfScreen> {
  final PdfExportService _service = const PdfExportService();

  String? _plannerId;
  ExportRangeMode _rangeMode = ExportRangeMode.currentWeek;
  PdfSheetsPerPage _sheetsPerPage = PdfSheetsPerPage.seven;
  bool _skipEmptyPages = false;
  DateTime _specificDate = DateTime.now();
  DateTime _customStart = DateTime.now();
  DateTime _customEnd = DateTime.now().add(const Duration(days: 6));
  late List<DateTime> _selectedMonths;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonths = [DateTime(now.year, now.month)];
  }

  Future<void> _pickDate({
    required DateTime initial,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: const Locale('it', 'IT'),
    );
    if (picked != null && mounted) {
      setState(() => onPicked(picked));
    }
  }

  Future<PdfExportConfig> _buildConfig() async {
    final planners = ref.read(plannersProvider);
    final active = ref.read(activePlannerProvider);
    final planner = planners.firstWhere(
      (p) => p.id == _plannerId,
      orElse: () => active,
    );
    final nav = ref.read(navigationProvider);
    final effective = ref.read(effectiveSettingsProvider(planner.id));
    final settings = ref.read(settingsProvider);

    return PdfExportConfig(
      planner: planner,
      rangeMode: _rangeMode,
      anchorDate: nav.focusedDate,
      specificDate: _specificDate,
      selectedMonths: _selectedMonths,
      customStart: _customStart,
      customEnd: _customEnd,
      sheetsPerPage: _sheetsPerPage,
      skipEmptyPages: _skipEmptyPages,
      firstDayOfWeek: settings.firstDayOfWeek,
      showTimeColumn: effective.showTimeColumn,
    );
  }

  Future<Map<String, DaySheet>> _loadSheetsMap(String plannerId) async {
    final repo = ref.read(repositoryProvider);
    final all = await repo.loadAllSheets();
    return {
      for (final s in all)
        if (s.plannerId == plannerId) s.dateKey: s,
    };
  }

  Future<void> _runAction(String action) async {
    setState(() => _busy = true);
    try {
      final config = await _buildConfig();
      final sheetsMap = await _loadSheetsMap(config.planner.id);
      final pdfBytes = await _service.buildPlannerPdf(
        config: config,
        sheetsByDateKey: sheetsMap,
      );

      final safeName = config.planner.name.replaceAll(RegExp(r'\s+'), '_');
      if (action == 'pdf') {
        await _service.shareBytes(
          pdfBytes,
          fileName: '${safeName}_planner.pdf',
          mimeType: 'application/pdf',
        );
      } else if (action == 'image') {
        final pngBytes = await _service.renderFirstPagePng(pdfBytes);
        if (pngBytes != null) {
          await _service.shareBytes(
            pngBytes,
            fileName: '${safeName}_pagina.png',
            mimeType: 'image/png',
          );
        }
      } else if (action == 'print') {
        await _service.printPdf(pdfBytes, jobName: config.planner.name);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final planners = ref.watch(plannersProvider);
    final activePlanner = ref.watch(activePlannerProvider);
    final selectedPlanner = planners.firstWhere(
      (p) => p.id == _plannerId,
      orElse: () => activePlanner,
    );

    final now = DateTime.now();
    final availableMonths = [
      for (var i = 0; i < 12; i++) DateTime(now.year, now.month + i),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Esporta PDF / Immagine e Stampa')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            initialValue: selectedPlanner.id,
            decoration: const InputDecoration(
              labelText: 'Planner da esportare',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final p in planners)
                DropdownMenuItem(value: p.id, child: Text(p.name)),
            ],
            onChanged: _busy ? null : (v) => setState(() => _plannerId = v),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<ExportRangeMode>(
            initialValue: _rangeMode,
            decoration: const InputDecoration(
              labelText: 'Intervallo di esportazione',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final m in ExportRangeMode.values)
                DropdownMenuItem(value: m, child: Text(m.labelIt)),
            ],
            onChanged: _busy
                ? null
                : (v) {
                    if (v != null) setState(() => _rangeMode = v);
                  },
          ),
          if (_rangeMode == ExportRangeMode.specificDay) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _pickDate(
                initial: _specificDate,
                onPicked: (d) => _specificDate = d,
              ),
              icon: const Icon(Icons.event),
              label: Text(
                'Giorno: ${DateFormat('dd/MM/yyyy').format(_specificDate)}',
              ),
            ),
          ],
          if (_rangeMode == ExportRangeMode.selectedMonths) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final m in availableMonths)
                  FilterChip(
                    label: Text(DateFormat('MMM yyyy', 'it_IT').format(m)),
                    selected: _selectedMonths.any(
                      (s) => s.year == m.year && s.month == m.month,
                    ),
                    onSelected: (sel) {
                      setState(() {
                        if (sel) {
                          _selectedMonths = [..._selectedMonths, m];
                        } else if (_selectedMonths.length > 1) {
                          _selectedMonths = _selectedMonths
                              .where(
                                (s) => !(s.year == m.year && s.month == m.month),
                              )
                              .toList();
                        }
                      });
                    },
                  ),
              ],
            ),
          ],
          if (_rangeMode == ExportRangeMode.customRange) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pickDate(
                      initial: _customStart,
                      onPicked: (d) => _customStart = d,
                    ),
                    child: Text(
                      'Da: ${DateFormat('dd/MM/yyyy').format(_customStart)}',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pickDate(
                      initial: _customEnd,
                      onPicked: (d) => _customEnd = d,
                    ),
                    child: Text(
                      'A: ${DateFormat('dd/MM/yyyy').format(_customEnd)}',
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'Impaginazione',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          SegmentedButton<PdfSheetsPerPage>(
            segments: const [
              ButtonSegment(
                value: PdfSheetsPerPage.one,
                label: Text('1 foglio'),
              ),
              ButtonSegment(
                value: PdfSheetsPerPage.two,
                label: Text('2 fogli'),
              ),
              ButtonSegment(
                value: PdfSheetsPerPage.seven,
                label: Text('7 fogli'),
              ),
            ],
            selected: {_sheetsPerPage},
            onSelectionChanged: _busy
                ? null
                : (s) => setState(() => _sheetsPerPage = s.first),
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Salta le pagine vuote'),
            subtitle: const Text(
              'Omette i giorni o le settimane senza contenuti scritti',
            ),
            value: _skipEmptyPages,
            onChanged: _busy
                ? null
                : (v) => setState(() => _skipEmptyPages = v),
          ),
          const SizedBox(height: 20),
          if (_busy)
            const Center(child: CircularProgressIndicator())
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: () => _runAction('pdf'),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Condividi PDF'),
                ),
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed: () => _runAction('image'),
                  icon: const Icon(Icons.image_outlined),
                  label: const Text('Condividi immagine (PNG)'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => _runAction('print'),
                  icon: const Icon(Icons.print_outlined),
                  label: const Text('Stampa'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
