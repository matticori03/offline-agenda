import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/models/holiday.dart';
import '../../../core/models/planner.dart';
import '../../planner/state/planner_providers.dart';
import '../services/holiday_catalog.dart';
import '../state/holidays_provider.dart';

/// Phase 9.1 — National holidays import, visual styling & clean removal screen.
class HolidaysScreen extends ConsumerStatefulWidget {
  const HolidaysScreen({super.key});

  @override
  ConsumerState<HolidaysScreen> createState() => _HolidaysScreenState();
}

class _HolidaysScreenState extends ConsumerState<HolidaysScreen> {
  String _selectedCountryCode = 'IT';
  String _customIsoCode = '';
  bool _useCustomCountry = false;
  String? _selectedPlannerId;
  late Set<int> _selectedYears;
  bool _preferOnline = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final currentYear = DateTime.now().year;
    _selectedYears = {currentYear};
  }

  Future<void> _pickColor({
    required String title,
    required Color initial,
    required ValueChanged<Color> onPicked,
  }) async {
    var temp = initial;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: ColorPicker(
            color: temp,
            onColorChanged: (c) => temp = c,
            pickersEnabled: const {
              ColorPickerType.wheel: true,
              ColorPickerType.accent: false,
              ColorPickerType.primary: true,
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Applica'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      onPicked(temp);
    }
  }

  String get _effectiveCountryCode =>
      _useCustomCountry && _customIsoCode.trim().length == 2
          ? _customIsoCode.trim().toUpperCase()
          : _selectedCountryCode;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final planners = ref.watch(plannersProvider);
    final weeklyPlanners =
        planners.where((p) => p.type == PlannerType.weekly).toList();
    final holidays = ref.watch(holidaysProvider);

    final activePlannerId =
        weeklyPlanners.any((p) => p.id == _selectedPlannerId)
            ? _selectedPlannerId!
            : (weeklyPlanners.any((p) => p.id == settings.activePlannerId)
                ? settings.activePlannerId!
                : (weeklyPlanners.isNotEmpty ? weeklyPlanners.first.id : ''));

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg =
        isDark ? const Color(0xFF1E1F22) : Color(settings.sheetColorValue);
    final rawHeaderBg =
        isDark && !settings.holidayApplyHeaderInDarkMode
            ? const Color(0xFF282A2F)
            : HolidayContrastUtils.compositeOver(
                Color(settings.holidayHeaderColorValue).withValues(alpha: 0.28),
                sheetBg,
              );
    final headerTextColor = isDark ? const Color(0xFFECEEF1) : Colors.black87;
    final holidayTextColor = settings.holidayHighlightName
        ? Color(settings.holidayTextColorValue)
        : (isDark ? const Color(0xFFECEEF1) : const Color(0xFF1E2022));

    final lowHeaderContrast = HolidayContrastUtils.hasLowHeaderContrast(
      headerBg: rawHeaderBg,
      headerText: headerTextColor,
    );
    final lowBodyContrast = HolidayContrastUtils.hasLowTextContrast(
      textColor: holidayTextColor,
      sheetBg: sheetBg,
    );

    final nowYear = DateTime.now().year;
    final yearChoices = [
      nowYear - 1,
      nowYear,
      nowYear + 1,
      nowYear + 2,
      nowYear + 3,
    ];

    // Group existing imported holidays by (plannerId, countryCode).
    final grouped = <({String plannerId, String countryCode}), List<HolidayEntry>>{};
    for (final h in holidays) {
      grouped.putIfAbsent(
        (plannerId: h.plannerId, countryCode: h.countryCode),
        () => [],
      ).add(h);
    }

    return Scaffold(
      appBar: AppBar(title: Text('Festività per Paese'.tr)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (weeklyPlanners.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Crea almeno un planner Settimanale per importare le festività con data.',
                ),
              ),
            )
          else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Importa festività nazionali'.tr,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _useCustomCountry ? 'CUSTOM' : _selectedCountryCode,
                      decoration: InputDecoration(
                        labelText: 'Paese'.tr,
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        for (final c in HolidayCatalog.builtInCountries)
                          DropdownMenuItem(
                            value: c.code,
                            child: Text('${c.flag} ${c.nameIt} (${c.code})'),
                          ),
                        const DropdownMenuItem(
                          value: 'CUSTOM',
                          child: Text('🌐 Altro codice ISO (richiede rete)'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          if (v == 'CUSTOM') {
                            _useCustomCountry = true;
                          } else {
                            _useCustomCountry = false;
                            _selectedCountryCode = v;
                          }
                        });
                      },
                    ),
                    if (_useCustomCountry) ...[
                      const SizedBox(height: 10),
                      TextField(
                        maxLength: 2,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Codice ISO a 2 lettere (es. JP, CA, NL)',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (v) => setState(() => _customIsoCode = v),
                      ),
                    ],
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: activePlannerId,
                      decoration: const InputDecoration(
                        labelText: 'Planner settimanale',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final p in weeklyPlanners)
                          DropdownMenuItem(value: p.id, child: Text(p.name)),
                      ],
                      onChanged: (v) => setState(() => _selectedPlannerId = v),
                    ),
                    const SizedBox(height: 12),
                    const Text('Anni da importare'),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final y in yearChoices)
                          FilterChip(
                            label: Text('$y'),
                            selected: _selectedYears.contains(y),
                            onSelected: (sel) {
                              setState(() {
                                if (sel) {
                                  _selectedYears.add(y);
                                } else if (_selectedYears.length > 1) {
                                  _selectedYears.remove(y);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aggiorna da calendario online (Nager.Date)'),
                      subtitle: const Text(
                        'Se offline o assente usa il catalogo integrato nel dispositivo',
                      ),
                      value: _preferOnline,
                      onChanged: (v) => setState(() => _preferOnline = v),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: _busy || _effectiveCountryCode.length != 2
                          ? null
                          : () async {
                              setState(() => _busy = true);
                              final messenger = ScaffoldMessenger.of(context);
                              final res = await ref
                                  .read(holidaysProvider.notifier)
                                  .importHolidays(
                                    plannerId: activePlannerId,
                                    countryCode: _effectiveCountryCode,
                                    years: _selectedYears.toList()..sort(),
                                    settings: settings,
                                    preferOnline: _preferOnline,
                                  );
                              if (!mounted) return;
                              setState(() => _busy = false);
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    res.added == 0
                                        ? 'Nessuna nuova festività trovata (${res.skippedExisting} già presenti).'
                                        : 'Importate ${res.added} festività per $_effectiveCountryCode (${res.skippedExisting} già presenti).',
                                  ),
                                ),
                              );
                            },
                      icon: _busy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.event_available_outlined),
                      label: const Text('Importa festività'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
                    Text(
                      'Aspetto sulle pagine'.tr,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            color: sheetBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: isDark && !settings.holidayApplyHeaderInDarkMode
                    ? Colors.grey.shade700
                    : Color(settings.holidayHeaderColorValue),
                width: 1.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: rawHeaderBg,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text(
                    'Domenica, 5 Aprile (Anteprima festività)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: headerTextColor,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Pasqua',
                    style: TextStyle(
                      color: holidayTextColor,
                      fontWeight: settings.holidayTextBold
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (lowHeaderContrast || lowBodyContrast) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade700),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.amber.shade800),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      lowBodyContrast
                          ? 'Contrasto basso tra colore festività e sfondo del foglio: potrebbe risultare poco leggibile.'
                          : 'Contrasto basso nell\'intestazione della festività rispetto al testo del giorno.',
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          ListTile(
            title: const Text('Colore intestazione giorno festivo'),
            subtitle: const Text(
              'Ha priorità anche sull\'evidenziazione del giorno corrente',
            ),
            trailing: CircleAvatar(
              backgroundColor: Color(settings.holidayHeaderColorValue),
            ),
            onTap: () => _pickColor(
              title: 'Colore intestazione festività',
              initial: Color(settings.holidayHeaderColorValue),
              onPicked: (c) => ref
                  .read(settingsProvider.notifier)
                  .update((s) => s.copyWith(holidayHeaderColorValue: c.toARGB32())),
            ),
          ),
          SwitchListTile(
            title: const Text('Applica intestazione in modalità scura'),
            value: settings.holidayApplyHeaderInDarkMode,
            onChanged: (v) => ref
                .read(settingsProvider.notifier)
                .update((s) => s.copyWith(holidayApplyHeaderInDarkMode: v)),
          ),
          SwitchListTile(
            title: const Text('Evidenzia nome festività in cima al foglio'),
            value: settings.holidayHighlightName,
            onChanged: (v) => ref
                .read(settingsProvider.notifier)
                .update((s) => s.copyWith(holidayHighlightName: v)),
          ),
          ListTile(
            title: const Text('Colore testo festività'),
            trailing: CircleAvatar(
              backgroundColor: Color(settings.holidayTextColorValue),
            ),
            onTap: () => _pickColor(
              title: 'Colore testo festività',
              initial: Color(settings.holidayTextColorValue),
              onPicked: (c) => ref
                  .read(settingsProvider.notifier)
                  .update((s) => s.copyWith(holidayTextColorValue: c.toARGB32())),
            ),
          ),
          SwitchListTile(
            title: const Text('Nome festività in grassetto'),
            value: settings.holidayTextBold,
            onChanged: (v) => ref
                .read(settingsProvider.notifier)
                .update((s) => s.copyWith(holidayTextBold: v)),
          ),
          if (grouped.isNotEmpty) ...[
            const Divider(),
            Text(
              'Festività importate attive',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final entry in grouped.entries)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.celebration_outlined),
                  title: Text(
                    '${entry.key.countryCode} — ${planners.where((p) => p.id == entry.key.plannerId).firstOrNull?.name ?? "Planner"}',
                  ),
                  subtitle: Text(
                    '${entry.value.length} festività (es. ${entry.value.first.name})',
                  ),
                  trailing: TextButton.icon(
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Rimuovere festività?'),
                          content: const Text(
                            'Verranno rimosse le festività importate non modificate. Le voci modificate manualmente sul foglio saranno conservate.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Annulla'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Rimuovi'),
                            ),
                          ],
                        ),
                      );
                      if (confirm != true || !mounted) return;
                      final messenger = ScaffoldMessenger.of(context);
                      final res = await ref
                          .read(holidaysProvider.notifier)
                          .removeHolidays(
                            plannerId: entry.key.plannerId,
                            countryCode: entry.key.countryCode,
                          );
                      if (!mounted) return;
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            'Rimosse ${res.removed} festività (${res.preservedManuallyEdited} modificate manualmente conservate).',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Rimuovi'),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
