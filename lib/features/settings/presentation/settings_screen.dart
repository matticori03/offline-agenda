import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/models/app_settings.dart';
import '../../backup/presentation/backup_screen.dart';
import '../../export/presentation/export_pdf_screen.dart';
import '../../holidays/presentation/holidays_screen.dart';
import '../../planner/state/planner_providers.dart';
import '../../planners_manager/presentation/manage_planners_screen.dart';
import '../../reminders/presentation/battery_guide_screen.dart';
import '../../reminders/presentation/recurrence_options_screen.dart';
import '../../reminders/presentation/reminders_screen.dart';
import '../../security/services/biometric_auth_service.dart';
import '../../widgets_config/presentation/home_widgets_settings_screen.dart';
import 'calendar_settings_screen.dart';
import 'checkbox_settings_screen.dart';
import 'day_headers_settings_screen.dart';
import 'handwriting_media_settings_screen.dart';
import 'interface_settings_screen.dart';
import 'per_planner_settings_screen.dart';
import 'shortcuts_settings_screen.dart';
import 'time_column_settings_screen.dart';
import 'toolbar_settings_screen.dart';

/// Main settings hub grouped cleanly by category.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(title: Text('Impostazioni'.tr)),
      body: ListView(
        children: [
          _SectionHeader('Aspetto'.tr),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text('Lingua'.tr),
            subtitle: Text(settings.language.label),
            onTap: () => _pickLanguage(context, ref, settings.language),
          ),
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: Text('Tema scuro'.tr),
            subtitle: Text(switch (settings.themeMode) {
              ThemeMode.system => 'Segui il sistema'.tr,
              ThemeMode.light => 'Modalità chiara'.tr,
              ThemeMode.dark => 'Modalità scura'.tr,
            }),
            onTap: () => _pickThemeMode(context, ref, settings.themeMode),
          ),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: Text('Personalizza fogli e layout'.tr),
            subtitle: Text(
              'Colori app e foglio, carattere, organizzazione fogli, righe'.tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const InterfaceSettingsScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.view_day_outlined),
            title: Text('Personalizza le intestazioni dei giorni'.tr),
            subtitle: Text(
              'Grassetto, icona oggi, colori dei giorni della settimana'.tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const DayHeadersSettingsScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.tune_outlined),
            title: Text('Impostazioni di ogni planner'.tr),
            subtitle: Text(
              'Separa colore app, foglio, layout o campo ora per singolo planner'
                  .tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const PerPlannerSettingsScreen(),
              ),
            ),
          ),
          const Divider(),
          _SectionHeader('Barra superiore & Navigazione'.tr),
          ListTile(
            leading: const Icon(Icons.apps_outlined),
            title: Text('Scorciatoie e icone della barra in alto'.tr),
            subtitle: Text(
              'Scegli le icone rapide, dimensione, allineamento e spaziatura'
                  .tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ShortcutsSettingsScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.book_outlined),
            title: Text('Gestisci planner'.tr),
            subtitle: Text('Crea, rinomina, riordina o elimina planner'.tr),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ManagePlannersScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.widgets_outlined),
            title: Text('Widget schermata Home'.tr),
            subtitle: Text(
              '4 formati (settimana, giorno), fonti, colori e frecce prev/succ'
                  .tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const HomeWidgetsSettingsScreen(),
              ),
            ),
          ),
          const Divider(),
          _SectionHeader('Calendario & Modifica'.tr),
          ListTile(
            leading: const Icon(Icons.calendar_today_outlined),
            title: Text('Calendario'.tr),
            subtitle: Text(settings.calendarSystem.labelIt.tr),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const CalendarSettingsScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.celebration_outlined),
            title: Text('Festività per Paese'.tr),
            subtitle: Text(
              'Importa festività nazionali (Italia e estero), colori intestazione e rimozione sicura'
                  .tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const HolidaysScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.check_box_outlined),
            title: Text('Personalizza le caselle di controllo'.tr),
            subtitle: Text(
              'Dimensione, colori, sposta completate in fondo, drag & drop, elenchi comprimibili'
                  .tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const CheckboxSettingsScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.text_format_outlined),
            title: Text('Impostazioni barra degli strumenti'.tr),
            subtitle: Text(
              'Ordine pulsanti, scorciatoie colore, formattazione fissa, palette'
                  .tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ToolbarSettingsScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.schedule_outlined),
            title: Text("Configura il campo dell'ora".tr),
            subtitle: Text(
              settings.showTimeColumn
                  ? '${AppStrings.isEnglish ? "Enabled" : "Attivo"} (${settings.use24HourFormat ? "24h" : "12h"})'
                  : (AppStrings.isEnglish ? 'Disabled' : 'Disattivato'),
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const TimeColumnSettingsScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.draw_outlined),
            title: Text('Scrittura a mano e allegati'.tr),
            subtitle: Text(settings.handwritingMode.labelIt.tr),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const HandwritingMediaSettingsScreen(),
              ),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.lock_outline),
            title: Text('Disattiva modifica testo (sola lettura)'.tr),
            subtitle: Text(
              'Blocca i fogli perché niente venga modificato per sbaglio'.tr,
            ),
            value: settings.readOnlyLocked,
            onChanged: (v) => ref
                .read(settingsProvider.notifier)
                .update((s) => s.copyWith(readOnlyLocked: v)),
          ),
          const Divider(),
          _SectionHeader('Promemoria e sveglie'.tr),
          ListTile(
            leading: const Icon(Icons.alarm_outlined),
            title: Text('Promemoria e sveglie'.tr),
            subtitle: Text(
              'Gestisci notifiche, sveglie silenziose e collegamenti ai fogli'
                  .tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const RemindersScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.repeat),
            title: Text('Opzioni di ripetizione'.tr),
            subtitle: Text(
              'Crea o rimuovi cadenze ogni X giorni o mesi'.tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const RecurrenceOptionsScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.battery_saver_outlined),
            title: Text('Permessi sveglie e batteria'.tr),
            subtitle: Text(
              'Notifiche, sveglie esatte e guida risparmio energetico Android'
                  .tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const BatteryGuideScreen(),
              ),
            ),
          ),
          const Divider(),
          _SectionHeader('Esportazione, Backup & Sicurezza'.tr),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: Text('Esporta PDF / Immagine e Stampa'.tr),
            subtitle: Text(
              '1, 2 o 7 fogli per pagina, salta vuoti, condivisione e stampa'
                  .tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ExportPdfScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.save_alt_outlined),
            title: Text('Backup e ripristino locale'.tr),
            subtitle: Text(
              'Archivio ZIP protetto da password (AES) o JSON leggibile'.tr,
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const BackupScreen(),
              ),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.fingerprint),
            title: Text('Blocco app con biometria / PIN'.tr),
            subtitle: Text(
              'Richiedi impronta digitale o PIN di sistema all’apertura dell’app'
                  .tr,
            ),
            value: settings.biometricLockEnabled,
            onChanged: (v) async {
              final bio = ref.read(biometricAuthServiceProvider);
              if (v) {
                final supported = await bio.isSupported();
                if (!supported) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Autenticazione biometrica o PIN non disponibile su questo dispositivo.',
                        ),
                      ),
                    );
                  }
                  return;
                }
                final ok = await bio.authenticate(
                  localizedReason: 'Conferma per attivare il blocco dell’app',
                );
                if (!ok) return;
              }
              await ref
                  .read(settingsProvider.notifier)
                  .update((s) => s.copyWith(biometricLockEnabled: v));
            },
          ),
        ],
      ),
    );
  }

  Future<void> _pickLanguage(
    BuildContext context,
    WidgetRef ref,
    AppLanguage current,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Scegli lingua'.tr),
        children: [
          for (final lang in AppLanguage.values)
            RadioListTile<AppLanguage>(
              title: Text(lang.label),
              value: lang,
              groupValue: current,
              onChanged: (v) {
                if (v != null) {
                  ref
                      .read(settingsProvider.notifier)
                      .update((s) => s.copyWith(language: v));
                }
                Navigator.pop(ctx);
              },
            ),
        ],
      ),
    );
  }

  Future<void> _pickThemeMode(
    BuildContext context,
    WidgetRef ref,
    ThemeMode current,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Tema scuro'.tr),
        children: [
          for (final entry in [
            (ThemeMode.system, 'Segui il sistema'.tr),
            (ThemeMode.light, 'Modalità chiara'.tr),
            (ThemeMode.dark, 'Modalità scura'.tr),
          ])
            RadioListTile<ThemeMode>(
              title: Text(entry.$2),
              value: entry.$1,
              groupValue: current,
              onChanged: (v) {
                if (v != null) {
                  ref
                      .read(settingsProvider.notifier)
                      .update((s) => s.copyWith(themeMode: v));
                }
                Navigator.pop(ctx);
              },
            ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
