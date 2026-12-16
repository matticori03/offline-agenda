import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
      appBar: AppBar(title: const Text('Impostazioni')),
      body: ListView(
        children: [
          const _SectionHeader('Aspetto'),
          ListTile(
            leading: const Icon(Icons.brightness_6_outlined),
            title: const Text('Tema scuro'),
            subtitle: Text(switch (settings.themeMode) {
              ThemeMode.system => 'Segui il sistema',
              ThemeMode.light => 'Modalità chiara',
              ThemeMode.dark => 'Modalità scura',
            }),
            onTap: () => _pickThemeMode(context, ref, settings.themeMode),
          ),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Personalizza fogli e layout'),
            subtitle: const Text(
              'Colori app e foglio, carattere, organizzazione fogli, righe',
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
            title: const Text('Personalizza le intestazioni dei giorni'),
            subtitle: const Text(
              'Grassetto, icona oggi, colori dei giorni della settimana',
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
            title: const Text('Impostazioni di ogni planner'),
            subtitle: const Text(
              'Separa colore app, foglio, layout o campo ora per singolo planner',
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const PerPlannerSettingsScreen(),
              ),
            ),
          ),
          const Divider(),
          const _SectionHeader('Barra superiore & Navigazione'),
          ListTile(
            leading: const Icon(Icons.apps_outlined),
            title: const Text('Scorciatoie e icone della barra in alto'),
            subtitle: const Text(
              'Scegli le icone rapide, dimensione, allineamento e spaziatura',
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
            title: const Text('Gestisci planner'),
            subtitle: const Text('Crea, rinomina, riordina o elimina planner'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ManagePlannersScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.widgets_outlined),
            title: const Text('Widget schermata Home'),
            subtitle: const Text(
              '4 formati (settimana, giorno), fonti, colori e frecce prev/succ',
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const HomeWidgetsSettingsScreen(),
              ),
            ),
          ),
          const Divider(),
          const _SectionHeader('Calendario & Modifica'),
          ListTile(
            leading: const Icon(Icons.calendar_today_outlined),
            title: const Text('Calendario'),
            subtitle: Text(settings.calendarSystem.labelIt),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const CalendarSettingsScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.celebration_outlined),
            title: const Text('Festività per Paese'),
            subtitle: const Text(
              'Importa festività nazionali (Italia e estero), colori intestazione e rimozione sicura',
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
            title: const Text('Personalizza le caselle di controllo'),
            subtitle: const Text(
              'Dimensione, colori, sposta completate in fondo, drag & drop, elenchi comprimibili',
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
            title: const Text('Impostazioni barra degli strumenti'),
            subtitle: const Text(
              'Ordine pulsanti, scorciatoie colore, formattazione fissa, palette',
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
            title: const Text("Configura il campo dell'ora"),
            subtitle: Text(
              settings.showTimeColumn
                  ? 'Attivo (${settings.use24HourFormat ? "24h" : "12h"}) • Compilazione automatica orari'
                  : 'Disattivato • Compilazione automatica orari',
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
            title: const Text('Scrittura a mano e allegati'),
            subtitle: Text(
              '${settings.handwritingMode.labelIt} • Foto, video, audio e file',
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const HandwritingMediaSettingsScreen(),
              ),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.lock_outline),
            title: const Text('Disattiva modifica testo (sola lettura)'),
            subtitle: const Text(
              'Blocca i fogli perché niente venga modificato per sbaglio',
            ),
            value: settings.readOnlyLocked,
            onChanged: (v) => ref
                .read(settingsProvider.notifier)
                .update((s) => s.copyWith(readOnlyLocked: v)),
          ),
          const Divider(),
          const _SectionHeader('Promemoria e sveglie'),
          ListTile(
            leading: const Icon(Icons.alarm_outlined),
            title: const Text('Promemoria e sveglie'),
            subtitle: const Text(
              'Gestisci notifiche, sveglie silenziose e collegamenti ai fogli',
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
            title: const Text('Opzioni di ripetizione'),
            subtitle: const Text('Crea o rimuovi cadenze ogni X giorni o mesi'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const RecurrenceOptionsScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.battery_saver_outlined),
            title: const Text('Permessi sveglie e batteria'),
            subtitle: const Text(
              'Notifiche, sveglie esatte e guida risparmio energetico Android',
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const BatteryGuideScreen(),
              ),
            ),
          ),
          const Divider(),
          const _SectionHeader('Esportazione, Backup & Sicurezza'),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: const Text('Esporta PDF / Immagine e Stampa'),
            subtitle: const Text(
              '1, 2 o 7 fogli per pagina, salta vuoti, condivisione e stampa',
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
            title: const Text('Backup e ripristino locale'),
            subtitle: const Text(
              'Archivio ZIP protetto da password (AES) o JSON leggibile',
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
            title: const Text('Blocco app con biometria / PIN'),
            subtitle: const Text(
              'Richiedi impronta digitale o PIN di sistema all’apertura dell’app',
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

  Future<void> _pickThemeMode(
    BuildContext context,
    WidgetRef ref,
    ThemeMode current,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Modalità chiara o scura'),
        children: [
          for (final entry in const [
            (ThemeMode.system, 'Segui il sistema'),
            (ThemeMode.light, 'Modalità chiara'),
            (ThemeMode.dark, 'Modalità scura'),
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
