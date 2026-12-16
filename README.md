# Offline Agenda — Planner Settimanale

> **Offline-first, zero ads, zero paywalls, zero tracking.**  
> 🇮🇹 [Leggi in Italiano](#italiano) · 🇬🇧 [Read in English (B2)](#english) · 📦 [Download APK (Releases)](https://github.com/matticori03/offline-agenda/releases/latest)

### Screenshots

| Vista Settimanale (7 fogli) / Weekly View | Vista Mensile / Monthly View |
| :---: | :---: |
| <img src="docs/screenshots/home_7_sheets.png" width="280" alt="Vista Settimanale 7 fogli" /> | <img src="docs/screenshots/monthly_view.png" width="280" alt="Vista Mensile" /> |

---

## <a id="italiano"></a>🇮🇹 Italiano

**Planner Settimanale** è un'applicazione Android realizzata in **Flutter + Kotlin** per organizzare settimane, attività giornaliere, appunti e promemoria in modo rapido, completamente **offline-first** e senza pubblicità, abbonamenti o telemetria.

### Funzionalità principali
- **Planner multipli (Settimanali e Fissi):** crea, rinomina, riordina ed elimina più planner con personalizzazioni indipendenti per singolo planner (colore app, colore foglio, layout, colonna ora).
- **5 layout dei fogli con animazioni fluide:**
  - *7 fogli* (settimana intera, con ridimensionamento manuale e modalità a 2 righe in orizzontale)
  - *2 fogli affiancati* e *2 fogli in pila* (con card attiva che sale in overlay all'apertura della tastiera)
  - *1 foglio* a schermo intero
  - *Vista mensile* espandibile/comprimibile con trascinamento continuo 1:1 (*Mese / 2 sett. / Sett.*) e overlay tastiera
  - Supporto *doppia settimana affiancata*, swipe orizzontale fluido e gira-foglio 3D opzionale
- **Editor Rich Text, Checklist e Colonna Ora:** formattazione compatibile Quill Delta (grassetto, corsivo, sottolineato, barrato, colori testo/evidenziatore personalizzabili), checklist con drag & drop tra giorni ed elenchi comprimibili, colonna orari 24h/12h sincronizzata con compilazione automatica.
- **Scrittura a mano nativa (ottimizzata per S Pen):** disegno diretto sui fogli con `perfect_freehand`, modalità *Mantieni calligrafia* oppure *Converti in testo* (Google ML Kit Digital Ink), esclusione dello stilo dagli swipe di cambio pagina.
- **Allegati multimediali:** foto (con ritaglio, compressione, zoom e rinomina), video, note vocali e documenti con schermata centralizzata *Foto e file*.
- **Produttività e Ricerca:** copia flessibile di giorni/settimane/planner (con Undo), sposta attività non completate, testi ripetuti intelligenti, cancellazione massiva e ricerca full-text (incluso il testo riconosciuto dalla calligrafia).
- **Blocchi Note:** gestione di più blocchi note indipendenti con pin, colori, ordinamento e layout a 2 colonne su tablet/pieghevoli.
- **Promemoria e Sveglie esatte:** notifiche standard e sveglie a schermo intero (`AlarmManager` + `SCHEDULE_EXACT_ALARM`) con ricorrenze personalizzabili e ripristino automatico al riavvio (`BOOT_COMPLETED`).
- **Festività per Paese:** catalogo offline leggero (Italia predefinita con calcolo Pasqua/Pasquetta + altri 11 paesi e supporto opzionale API Nager.Date), colorazione prioritaria dell'intestazione festiva con controllo contrasto WCAG e rimozione sicura che preserva le modifiche manuali.
- **Esportazione, Backup e Sicurezza:** esportazione PDF/Immagine e stampa con paginazione intelligente, backup locale JSON o archivio ZIP cifrato AES con password, blocco biometrico (`local_auth`).
- **4 Widget Android Home Screen:** Settimana, Giorno piccolo, Giorno largo e Giorno grande, configurabili singolarmente con colori indipendenti e frecce prev/succ.

### Stack tecnico & Architettura
- **UI & Logica:** Flutter (Dart), state management con `flutter_riverpod`.
- **Persistenza locale:** `hive_ce` con avvio parallelo dei 3 box essenziali (`planners`, `sheets`, `settings`) e caricamento lazy degli altri box secondari per un avvio rapido.
- **Moduli nativi Android (Kotlin):** `AlarmSchedulerHelper` / `ReminderAlarmReceiver` / `ReminderBootReceiver` / `AlarmRingingActivity` e 4 `AppWidgetProvider` per i widget della schermata Home.
- **Ottimizzazione Release:** compilazione AOT ARM64 con R8 (`isMinifyEnabled` + `isShrinkResources`) e tree-shaking dei font icone.

### Compilazione e Test
```bash
# 1. Installa le dipendenze
flutter pub get

# 2. Analisi statica e test automatici
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test

# 3. Compila APK Release ottimizzato (ARM64)
flutter build apk --release --target-platform android-arm64
```

---

## <a id="english"></a>🇬🇧 English

**Weekly Planner** is an Android application built with **Flutter + Kotlin** to organize weeks, daily tasks, notes, and reminders quickly and reliably. It is designed to be **offline-first**, with **no ads, no paywalls, and no commercial tracking**.

### Key Features
- **Multiple Planners (Weekly & Fixed):** create, rename, reorder, and delete planners, with optional per-planner overrides (app color, sheet color, layout mode, time column).
- **5 Sheet Layouts with Smooth Animations:**
  - *7 Sheets* (full week, manual column resizing, and 2-row landscape mode)
  - *2 Sheets Side-by-Side* and *2 Sheets Stacked* (with keyboard-aware overlay so the active sheet rises above the keyboard while typing)
  - *1 Sheet* full-screen day view
  - *Monthly View* with smooth 1:1 interactive vertical drag (*Month / 2 Weeks / Week*) and keyboard overlay
  - Optional *Dual-Week* view, interactive horizontal page swipe, and 3D page-turn animation
- **Rich Text Editor, Checklists & Time Column:** Quill-Delta-compatible formatting (bold, italic, underline, strikethrough, custom text/highlight palettes), checklists with cross-day drag & drop and collapsible sections, and a synchronized 24h/12h time column with auto-fill.
- **Direct Handwriting (S Pen Friendly):** smooth in-place ink drawing via `perfect_freehand`, *Keep Handwriting* or *Convert to Text* mode (Google ML Kit Digital Ink), with stylus gestures isolated from page swipes.
- **Media Attachments:** photos (crop, compress, fullscreen zoom, rename), videos, voice notes, and generic files managed in a unified *Photos & Files* screen.
- **Productivity & Full-Text Search:** flexible day/week/planner copying (with Undo), move unfinished tasks, smart recurring text rules, bulk clear, and full-text search across sheets, attachment names, and recognized handwriting.
- **Notebooks:** independent notebooks with pinned notes, custom colors, sorting options, and a 2-column tablet/foldable layout.
- **Reminders & Exact Alarms:** standard notifications and full-screen alarms (`AlarmManager` + `SCHEDULE_EXACT_ALARM`) with custom recurrences and automatic restore after reboot (`BOOT_COMPLETED`).
- **National Holidays:** lightweight offline holiday engine (Italy preselected with Gregorian Easter/Easter Monday + 11 additional countries, plus optional Nager.Date online lookup), priority holiday header styling with WCAG low-contrast warnings, and safe removal that keeps manual edits.
- **Export, Backup & Security:** PDF/image export and printing with smart overflow pagination, local JSON or AES password-encrypted ZIP backups, and biometric app lock (`local_auth`).
- **4 Android Home Screen Widgets:** Week, Day Small, Day Wide, and Day Large, each independently configurable with custom colors and previous/next navigation arrows.

### Tech Stack & Architecture
- **UI & Business Logic:** Flutter (Dart) with `flutter_riverpod`.
- **Local Storage:** `hive_ce` using parallel startup for the 3 core boxes (`planners`, `sheets`, `settings`) and lazy loading for secondary boxes to keep cold starts fast.
- **Native Android Modules (Kotlin):** exact alarm scheduling/boot receivers and 4 native `AppWidgetProvider` home-screen widgets.
- **Release Optimization:** ARM64 AOT builds with R8 code/resource shrinking and automatic icon font tree-shaking.

### Build & Test
```bash
# 1. Fetch dependencies
flutter pub get

# 2. Run static analysis and unit/widget tests
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test

# 3. Build optimized Release APK (ARM64)
flutter build apk --release --target-platform android-arm64
```
