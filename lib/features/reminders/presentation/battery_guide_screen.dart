import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/reminder_scheduler.dart';
import '../state/reminders_providers.dart';

/// Displays Android exact-alarm / notification / battery permissions & OEM setup guide.
class BatteryGuideScreen extends ConsumerStatefulWidget {
  const BatteryGuideScreen({super.key});

  @override
  ConsumerState<BatteryGuideScreen> createState() => _BatteryGuideScreenState();
}

class _BatteryGuideScreenState extends ConsumerState<BatteryGuideScreen>
    with WidgetsBindingObserver {
  ReminderPermissionStatus _status = ReminderPermissionStatus.unknown;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final s = await ref.read(reminderSchedulerProvider).getPermissionStatus();
    if (mounted) {
      setState(() {
        _status = s;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheduler = ref.read(reminderSchedulerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Permessi sveglie e batteria'),
        actions: [
          IconButton(
            tooltip: 'Aggiorna stato',
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _PermissionTile(
                  icon: Icons.notifications_active_outlined,
                  title: 'Notifiche Android',
                  subtitle: _status.notificationsGranted
                      ? 'Consenso attivo per avvisi e sveglie.'
                      : 'Necessario per mostrare promemoria e avvisi a schermo intero.',
                  granted: _status.notificationsGranted,
                  actionLabel: 'Consenti',
                  onAction: () async {
                    await scheduler.requestNotificationPermission();
                    await _refresh();
                  },
                ),
                const SizedBox(height: 10),
                _PermissionTile(
                  icon: Icons.alarm_on_outlined,
                  title: 'Sveglie e promemoria esatti',
                  subtitle: _status.exactAlarmsGranted
                      ? 'Abilitato per attivare le sveglie all’orario preciso.'
                      : 'Attiva "Sveglie e promemoria" nelle impostazioni di sistema.',
                  granted: _status.exactAlarmsGranted,
                  actionLabel: 'Apri impostazioni',
                  onAction: () => scheduler.openExactAlarmSettings(),
                ),
                const SizedBox(height: 10),
                _PermissionTile(
                  icon: Icons.battery_saver_outlined,
                  title: 'Ottimizzazione batteria',
                  subtitle: _status.ignoringBatteryOptimizations
                      ? 'Nessuna restrizione batteria: affidabilità massima.'
                      : 'Imposta "Nessuna restrizione" per evitare ritardi o blocchi in standby.',
                  granted: _status.ignoringBatteryOptimizations,
                  actionLabel: 'Disattiva ottimizzazione',
                  onAction: () => scheduler.openBatteryOptimizationSettings(),
                ),
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Guida rapida per dispositivi Android',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          '• Samsung (One UI): Impostazioni > App > Planner Settimanale > Batteria > "Nessuna restrizione". Verifica anche che l’app non sia in "App in sospensione".\n\n'
                          '• Xiaomi / Redmi / POCO: attiva "Avvio automatico" nelle info dell’app e imposta Risparmio energetico su "Nessuna restrizione".\n\n'
                          '• OPPO / Realme / OnePlus: consenti "Attività in background" e "Avvio automatico".',
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => scheduler.openAppSettings(),
                          icon: const Icon(Icons.settings_applications_outlined),
                          label: const Text("Apri dettagli app nel sistema"),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  const _PermissionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final statusColor = granted ? Colors.green : Colors.orange;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: statusColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          granted ? 'Attivo' : 'Da attivare',
                          style: const TextStyle(fontSize: 11),
                        ),
                        backgroundColor: statusColor.withValues(alpha: 0.16),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle),
                  if (!granted) ...[
                    const SizedBox(height: 8),
                    FilledButton.tonal(
                      onPressed: onAction,
                      child: Text(actionLabel),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
