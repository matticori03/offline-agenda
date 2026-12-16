import '../models/app_settings.dart';

/// Lightweight IT/EN localization lookup for Offline Agenda.
///
/// Keeping Italian strings as keys preserves 100% compatibility with existing
/// widget tests while enabling instant runtime switching to English.
class AppStrings {
  const AppStrings._();

  static AppLanguage currentLanguage = AppLanguage.italian;

  static bool get isEnglish => currentLanguage == AppLanguage.english;
  static String get languageCode => currentLanguage.languageCode;

  static String tr(String italianText) {
    if (!isEnglish) return italianText;
    return _en[italianText] ?? italianText;
  }

  static String weekRangeLabel({
    required bool showWeekNumber,
    required int weekNum,
    required String startStr,
    required String endStr,
  }) {
    if (!showWeekNumber) return '$startStr – $endStr';
    return isEnglish
        ? 'Wk. $weekNum • $startStr – $endStr'
        : 'Sett. $weekNum • $startStr – $endStr';
  }

  static String fixedPlannerLabel(String name) =>
      isEnglish ? '$name (Fixed)' : '$name (Fisso)';

  static const Map<String, String> _en = {
    // App & Navigation
    'Planner Settimanale': 'Offline Agenda',
    'Altre opzioni': 'More options',
    'Gestisci planner': 'Manage planners',
    'Organizzazione dei fogli': 'Sheet layout',
    'Termina ridimensionamento': 'Finish resizing',
    'Ridimensiona i fogli manualmente': 'Resize sheets manually',
    'Scegli la data': 'Pick date',
    'Vai a oggi': 'Go to today',
    'Attiva modifica testo': 'Enable text editing',
    'Blocca i fogli (sola lettura)': 'Lock sheets (read-only)',
    'Mostra solo una settimana': 'Show single week',
    'Mostra due settimane': 'Show two weeks',
    'Foto e file': 'Photos & files',
    'Blocchi note': 'Notebooks',
    'Promemoria e sveglie': 'Reminders & alarms',
    'Esporta / Stampa PDF': 'Export / Print PDF',
    'Cerca': 'Search',
    'Copia': 'Copy',
    'Sposta attività non completate': 'Move unfinished tasks',
    'Ripeti testo': 'Repeat text',
    'Cancella fogli': 'Clear sheets',
    'Lingua': 'Language',
    'Impostazioni': 'Settings',
    'Scegli lingua': 'Choose language',
    'Seleziona la lingua dell\'app': 'Select app language',
    'Solo nei planner settimanali': 'Weekly planners only',
    'La vista mensile è disponibile solo nei planner settimanali':
        'Monthly view is only available in weekly planners',
    'Principale': 'Main',

    // Layout modes & enums
    '7 fogli (settimanale)': '7 sheets (weekly)',
    '2 fogli affiancati': '2 sheets side-by-side',
    '2 fogli in pila': '2 sheets stacked',
    '1 foglio (schermo intero)': '1 sheet (full screen)',
    'Mensile': 'Monthly',
    'Da sinistra a destra': 'Left to right',
    "Dall'alto verso il basso": 'Top to bottom',
    'Accanto al menu': 'Near menu',
    'Al centro': 'Centered',
    'Opposte al menu': 'Opposite menu',
    'Distribuite': 'Distributed',
    'Selettore data': 'Date picker',
    'Cambia organizzazione': 'Change layout',
    'Blocco sola lettura': 'Read-only lock',
    'Doppia settimana': 'Dual week',
    'Mantieni calligrafia': 'Keep handwriting',
    'Converti in testo': 'Convert to text',
    'Disattivata': 'Disabled',
    'S Pen: Calligrafia (tocca per Converti in testo)':
        'S Pen: Handwriting (tap for Convert to text)',
    'S Pen: Converti in testo (tocca per disattivare)':
        'S Pen: Convert to text (tap to disable)',
    'S Pen: Disattivata (tocca per Calligrafia)':
        'S Pen: Disabled (tap for Handwriting)',
    'Gregoriano': 'Gregorian',
    'Egiriano (islamico)': 'Hijri (Islamic)',
    'Persiano (egiriano solare)': 'Persian (Solar Hijri)',
    'Etiope': 'Ethiopian',
    'Nepalese (Bikram Sambat)': 'Nepali (Bikram Sambat)',

    // Monthly layout & Sheet card
    'Mese': 'Month',
    '2 sett.': '2 wks',
    'Sett.': 'Wk',
    'Promemoria': 'Reminder',
    'Attività': 'Task',
    'Tocca un foglio per formattare il testo': 'Tap a sheet to format text',

    // SettingsScreen
    'Aspetto': 'Appearance',
    'Tema scuro': 'Dark theme',
    'Segui il sistema': 'Follow system',
    'Modalità chiara': 'Light mode',
    'Modalità scura': 'Dark mode',
    'Personalizza fogli e layout': 'Customize sheets & layout',
    'Colori app e foglio, carattere, organizzazione fogli, righe':
        'App & sheet colors, font, layout, ruled lines',
    'Personalizza le intestazioni dei giorni': 'Customize day headers',
    'Grassetto, icona oggi, colori dei giorni della settimana':
        'Bold weight, today icon, weekday colors',
    'Impostazioni di ogni planner': 'Per-planner settings',
    'Separa colore app, foglio, layout o campo ora per singolo planner':
        'Separate app color, sheet color, layout, or time column per planner',
    'Barra superiore & Navigazione': 'Top bar & Navigation',
    'Scorciatoie e icone della barra in alto': 'Top bar shortcuts & icons',
    'Scegli le icone rapide, dimensione, allineamento e spaziatura':
        'Choose quick icons, size, alignment, and spacing',
    'Crea, rinomina, riordina o elimina planner':
        'Create, rename, reorder, or delete planners',
    'Widget schermata Home': 'Home screen widgets',
    '4 formati (settimana, giorno), fonti, colori e frecce prev/succ':
        '4 sizes (week, day), sources, colors, and prev/next arrows',
    'Calendario & Modifica': 'Calendar & Editing',
    'Calendario': 'Calendar',
    'Festività per Paese': 'Holidays by country',
    'Importa festività nazionali (Italia e estero), colori intestazione e rimozione sicura':
        'Import national holidays (Italy & abroad), header colors, and safe removal',
    'Personalizza le caselle di controllo': 'Customize checkboxes',
    'Dimensione, colori, sposta completate in fondo, drag & drop, elenchi comprimibili':
        'Size, colors, move completed to bottom, drag & drop, collapsible lists',
    'Impostazioni barra degli strumenti': 'Formatting toolbar settings',
    'Ordine pulsanti, scorciatoie colore, formattazione fissa, palette':
        'Button order, color shortcuts, sticky formatting, palettes',
    "Configura il campo dell'ora": 'Configure time column',
    'Scrittura a mano e allegati': 'Handwriting & attachments',
    'Disattiva modifica testo (sola lettura)': 'Disable text editing (read-only)',
    'Blocca i fogli perché niente venga modificato per sbaglio':
        'Lock sheets so nothing is edited by mistake',
    'Gestisci notifiche, sveglie silenziose e collegamenti ai fogli':
        'Manage notifications, silent alarms, and sheet links',
    'Opzioni di ripetizione': 'Recurrence options',
    'Crea o rimuovi cadenze ogni X giorni o mesi':
        'Create or remove custom intervals every X days or months',
    'Permessi sveglie e batteria': 'Alarm & battery permissions',
    'Notifiche, sveglie esatte e guida risparmio energetico Android':
        'Notifications, exact alarms, and Android battery optimization guide',
    'Esportazione, Backup & Sicurezza': 'Export, Backup & Security',
    'Esporta PDF / Immagine e Stampa': 'Export PDF / Image & Print',
    '1, 2 o 7 fogli per pagina, salta vuoti, condivisione e stampa':
        '1, 2, or 7 sheets per page, skip empty, share, and print',
    'Backup e ripristino locale': 'Local backup & restore',
    'Archivio ZIP protetto da password (AES) o JSON leggibile':
        'Password-protected ZIP archive (AES) or readable JSON',
    'Blocco app con biometria / PIN': 'App lock with biometrics / PIN',
    'Richiedi impronta digitale o PIN di sistema all’apertura dell’app':
        'Require fingerprint or system PIN when opening the app',

    // Holidays screen
    'Importa festività nazionali': 'Import national holidays',
    'Paese': 'Country',
    'Planner settimanale': 'Weekly planner',
    'Anni da importare': 'Years to import',
    'Aggiorna da calendario online (Nager.Date)':
        'Fetch from online calendar (Nager.Date)',
    'Se offline o assente usa il catalogo integrato nel dispositivo':
        'Uses built-in offline catalog when offline or unavailable',
    'Importa festività': 'Import holidays',
    'Aspetto sulle pagine': 'Appearance on sheets',
    'Colore intestazione giorno festivo': 'Holiday header color',
    "Ha priorità anche sull'evidenziazione del giorno corrente":
        'Takes priority over today header highlight',
    'Applica intestazione in modalità scura': 'Apply header in dark mode',
    'Evidenzia nome festività in cima al foglio':
        'Highlight holiday name at top of sheet',
    'Colore testo festività': 'Holiday text color',
    'Nome festività in grassetto': 'Bold holiday name',
    'Festività importate attive': 'Active imported holidays',
    'Rimuovi': 'Remove',
    'Annulla': 'Cancel',
    'Applica': 'Apply',
    'Rimuovere festività?': 'Remove holidays?',
    'Verranno rimosse le festività importate non modificate. Le voci modificate manualmente sul foglio saranno conservate.':
        'Unmodified imported holidays will be removed. Manually edited entries on sheets will be preserved.',
    'Chiudi': 'Close',
    'Salva': 'Save',
    'Elimina': 'Delete',
    'Conferma': 'Confirm',
    'OK': 'OK',
  };
}

/// Concise extension for translating Italian UI strings to the active language.
extension AppTranslationExtension on String {
  String get tr => AppStrings.tr(this);
}
