# Implementation Plan — Weekly Planner (Offline-First, Zero Ads)

Piano di implementazione completo per la ricostruzione di **Planner Settimanale** (`weekly_planner`) basato sull'analisi dell'APK originale `com.jonasbernardo.developer.planejamento_semanal` (v11.2.6), con tutte le funzionalità sbloccate fin da subito e senza pubblicità, paywall o tracciamento commerciale.

---

## 0. Esclusioni (Zero Pubblicità, Zero Affiliazioni, Zero Paywall)

Rispetto all'APK originale, vengono rimossi completamente:
- ❌ **Annunci pubblicitari:** rimozione totale di `google_mobile_ads` (AdMob banner, interstitial, video premiati), `AD_ID`, `ACCESS_ADSERVICES_TOPICS` e relativi dialog (`offline_ads_dialog`, messaggi "Rimuovi gli annunci").
- ❌ **Paywall, abbonamenti e licenze:** rimozione di `purchases_flutter` (RevenueCat), `Adapty`, Google Play Billing, `com.pairip.licensecheck`, limiti artificiali (4 notifiche massime, 1 foto/allegato per foglio, prove gratuite a tempo di 2 o 7 giorni) e banner promozionali/sconti.
- ❌ **Cross-promotion e telemetria commerciale:** rimozione della sezione *"Le mie altre app"* (`bloco_de_notas`, `ordus`), dialog *"Valuta/Condividi l'app"*, `firebase_analytics`, `BIND_GET_INSTALL_REFERRER_SERVICE`, `age_range_signals`.
- ✅ **Tutte le funzionalità (incluse quelle originariamente marcate Premium) sono 100% sbloccate nativamente.**

---

## 1. Stack Tecnico & Architettura

- **Framework principale:** **Flutter (Dart)** per l'intera UI, logica applicativa, editor rich text, disegno a mano libera, rendering PDF e supporto multi-schermo (smartphone, tablet, pieghevoli, landscape, mouse/tastiera).
- **Moduli nativi Android (Kotlin):** piccoli moduli mirati nella cartella `android/`:
  - 4 `AppWidgetProvider` per i widget della schermata iniziale (`home_widget` + rendering immagine/RemoteViews).
  - Scheduling preciso di sveglie e notifiche (`AlarmManager` con `SCHEDULE_EXACT_ALARM` / `USE_FULL_SCREEN_INTENT` e `BroadcastReceiver` per `RECEIVE_BOOT_COMPLETED`).
  - `FileProvider` per apertura/condivisione allegati e stampa.
- **Architettura:** Clean / Feature-first **offline-first** (gestione stato con `Riverpod` o `get_it` + `ValueNotifier`). Nessun account obbligatorio per utilizzare l'app.
- **Persistenza locale atomica:** **Drift (SQLite)** o **Hive CE** con salvataggio atomico/transazionale (protezione contro spegnimenti improvvisi del dispositivo) + directory locale dedicata per file multimediali/allegati con metadati indicizzati.
- **Riferimenti al decompilato (solo consultazione):**
  - Artefatti decompilati in `/home/matticori/Scrivania/REA_PROJECTS/com.jonasbernardo.developer.planejamento_semanal/apktool_base/`:
    - `AndroidManifest.xml` (permessi, receiver, activity, service).
    - `res/layout/` e `res/xml/` (layout e configurazione dei 4 widget: `news_widget`, `umafolhapequena`, `folhaquatroporum`, `duas_folhas_layout`).
    - `assets/flutter_assets/assets/l10n/it.json` (1.609 stringhe UI di riferimento).
    - `assets/flutter_assets/assets/tutoriais/it.json` (specifiche funzionali dei 25 flussi principali).

---

## 2. Modello Dati Offline-First

| Entità | Campi chiave |
|---|---|
| **`Planner`** | `id`, `name`, `type` (`weekly` \| `fixed`), `sortOrder`, `overrideSettings` (colore app, colore foglio, layout, campo ora), `createdAt`, `updatedAt` |
| **`DaySheet`** | `id` (`plannerId` + `YYYY-MM-DD` per settimanali, o `weekday 1..7` per i fissi), `plannerId`, `dateKey`, `bodyDeltaJson` (Quill Delta con embed foto/video/audio/file/handwriting), `timeColumnLines` (lista orari allineata alle righe), `updatedAt` |
| **`Attachment`** | `id`, `type` (`image` \| `video` \| `audio` \| `file`), `displayName` (rinominabile e ricercabile), `localPath`, `mimeType`, `sizeBytes`, `displayMode` (`chip` \| `small` \| `medium` \| `large`), `linkedSheetIds`, `createdAt` |
| **`HandwritingStrokeBlock`** | `id`, `strokesJson` (coordinate e pressione S Pen via `perfect_freehand`), `recognizedText` (da ML Kit Digital Ink, indicizzato per la ricerca), `mode` (`keepInk` \| `convertToText`), `createdAt` |
| **`RepeatedTextRule`** | `id`, `plannerId`, `contentDelta`, `scheduleType` (`daily` \| `weekdaysEveryNWeeks` \| `daysOfMonth` \| `yearly`), `intervalValue`, `weekdaysMask`, `dayOfMonth`, `startDate`, `endDate`, `sortOrder`, `appliedDates`, `detachedDates` (giorni modificati a mano preservati) |
| **`Notebook` & `Note`** | `Notebook(id, name, sortOrder, createdAt)` → `Note(id, notebookId, title, bodyDeltaJson, colorHex, isPinned, createdAt, updatedAt)` |
| **`Reminder`** | `id`, `type` (`notification` \| `alarm`), `title`, `dateTime`, `recurrence` (`once` \| `daily` \| `weekly` \| `monthly` \| `yearly` \| `everyXDays` \| `everyXMonths`), `recurrenceInterval`, `linkedPlannerId`, `linkedDate`, `soundUri`, `vibrateInSilent`, `isActive` |
| **`AppSettings`** | Tema (`light`/`dark`/`system`), colori globali (app, foglio, intestazioni per giorno, oggi), font e dimensione testo, configurazione righe fogli, formato ora (24h/12h), calendario secondario (`gregorian`/`hijri` con offset ±1/`persian`/`ethiopian`/`nepali` + flag `showGregorian`), configurazione barra editor e scorciatoie top-bar (dimensione/allineamento/spaziatura), blocco biometrico |
| **`WidgetConfig`** | `appWidgetId`, `widgetKind` (`week` \| `daySmall` \| `dayWide` \| `dayLarge`), `sourceType` (`activePlanner` \| `specificPlanner` \| `notebook` \| `specificNote` \| `latestNote`), `sourceId`, `showArrows`, `useAppColors`, `headerColorHex`, `sheetColorHex`, `backgroundColorHex`, `fontSize` |

---

## 3. Piano di Implementazione a Fasi (Fasi 1 → 8)

### Fase 1 — Core Planner, Layout Fogli & Personalizzazione UI
1. **Gestione Planner multipli:**
   - Creazione, rinomina, riordino ed eliminazione (con vincolo di almeno 1 planner attivo) di planner **Settimanali** (nuova pagina ogni settimana) e **Fissi** (singola settimana routine senza date).
   - Validazione nomi (non vuoto, nessun duplicato, nessun carattere `/`, prima lettera valida dove richiesto).
2. **Layout dei fogli (Organizzazione fogli):**
   - **7 fogli** (settimana completa), con **ridimensionamento manuale** tramite barre trascinabili e ripristino dimensioni predefinite.
   - **7 fogli su 2 righe in orizzontale** (Lun–Mer sopra, Gio–Dom sotto) per tablet/landscape.
   - **2 fogli** (affiancati o in pila) con scorrimento di 2 giorni alla volta.
   - **1 foglio** (giorno a schermo intero; apribile anche toccando l'intestazione giorno/data in 7 fogli o 2 fogli).
   - **Vista Mensile** (solo nei planner settimanali): calendario mensile espandibile/comprimibile tramite swipe (Mese / 2 settimane / Settimana) con colore personalizzabile per i fine settimana.
   - **Doppia settimana affiancata** (tablet, pieghevoli aperti, orizzontale): due settimane dello stesso planner o due planner diversi fianco a fianco.
   - **Animazione gira-foglio** (opzionale per 7 fogli e 2 giorni affiancati) + freccia indicatore contenuto nascosto quando i fogli scorrono.
   - Direzione giorni configurabile (sinistra→destra / alto→basso), primo giorno della settimana configurabile, numero settimana opzionale, data abbreviata/migliorata, modalità orizzontale.
3. **Navigazione & Top Bar personalizzabile:**
   - **Selettore data** (salto a qualsiasi data), pulsante **"Vai a oggi"**, **Barra scorciatoie** con attivazione singola per ogni funzione rapida e personalizzazione di **dimensione, allineamento e spaziatura icone**.
   - **Modalità sola lettura ("Blocca fogli / Disattiva modifica testo")** per evitare modifiche accidentali.
   - **Impostazioni per singolo planner:** scelta granulare di cosa separare per planner (colore app, colore foglio, layout, campo ora) rispetto all'impostazione globale.
4. **Temi, Colori & Sistemi di Calendario:**
   - Modalità Chiara / Scura / Sistema, selettore colore app e colore foglio (ruota colori), righe dei fogli on/off, scelta font e dimensione carattere (anteprima live).
   - Personalizzazione intestazioni giorno: dimensione intestazione, intensità grassetto, icona indicatore, colore per ogni giorno della settimana, evidenziazione giorno corrente.
   - **Calendari secondari:** Gregoriano + Egira (islamico con regolazione ±1 giorno), Persiano, Etiope, Nepalese, con opzione *"Mostra anche la data gregoriana"*.
   - **Supporto Tastiera fisica, Mouse & Touchpad:** `Ctrl+A/C/X/V/Z/Y`, `Esc`, `Tab`/Frecce tra giorni, `Enter` per iniziare a scrivere, triplo tap/clic per selezionare paragrafo, clic destro per menu contestuali, `Ctrl+rotellina` / pinch touchpad per dimensione testo.

---

### Fase 2 — Editor Rich Text, Checklist Avanzate & Colonna Orari
1. **Editor basato su Quill Delta (`flutter_quill` / `dart_quill_delta`):**
   - Formattazione: grassetto, corsivo, sottolineato, barrato, colore testo, colore sfondo/evidenziatore (palette personalizzabili: aggiungi/modifica/elimina colori), allineamento, elenchi puntati, numerati, checklist, cancella tutta la formattazione, undo/redo rigorosamente isolati per singolo foglio.
   - **Barra degli strumenti configurabile:** riordino pulsanti, mostra/nascondi elementi, nascondi automaticamente, **3 scorciatoie colore rapide**, opzione **"Mantieni formattazione fissa"** su nuove righe e altri fogli, chiusura automatica palette all'inizio della digitazione.
2. **Checklist avanzate:**
   - Colore caselle di controllo, colore testo completato, linea barrata automatica al completamento, **dimensione ridotta delle checkbox** (lasciando invariata la dimensione del testo).
   - **Sposta automaticamente le attività completate alla fine** dell'elenco (opzionale).
   - **Drag & drop delle attività:** pressione prolungata sulla casella di controllo per riordinare sulla stessa pagina o trascinare l'attività su un altro giorno visibile sullo schermo.
   - **Checklist comprimibili:** una riga di testo immediatamente sopra una lista di checkbox funge da titolo collassabile con freccia mostra/nascondi.
3. **Colonna Campo Ora:**
   - Attivabile globalmente o per singolo planner, formato 24h o 12h (AM/PM).
   - **Sincronizzazione foglio ↔ campo ora:** andando a capo nel foglio, la colonna ora rimane allineata verticalmente.
   - **Compilazione automatica orari:** configurazione ora inizio/fine senza conflitti e intervallo in minuti/ore/personalizzato, applicabile ai giorni della settimana e mesi selezionati.

---

### Fase 3 — Scrittura a Mano (S Pen / Stilo / Dito) & Allegati Multimediali
1. **Scrittura a mano (ottimizzata per S Pen):**
   - Motore tratti fluido (`perfect_freehand`) con riconoscimento automatico di stilo/S Pen vs dito, più scorciatoia **"Scrivi con il dito"** (1 dito scrive sulla pagina, 2 dita scorrono o cambiano settimana).
   - 3 modalità: **Mantieni la mia calligrafia** (renderizzata inline e indicizzata per la ricerca), **Converti in testo digitato** (via **Google ML Kit Digital Ink Recognition** con download modello lingua on-demand), **Disattivata**.
2. **Foto, Video, Audio e Documenti inline:**
   - **Foto:** scatta foto o scegli dalla galleria, ritaglio (`image_cropper`), compressione automatica, **rinomina foto** (ricercabile per nome), salvataggio nella galleria, condivisione con nome file leggibile, visualizzatore fullscreen con zoom (incluso supporto scroll per screenshot lunghi), modalità: chip minimizzato / Piccola / Media / Grande / sposta su riga a sé.
   - **Video:** seleziona da galleria o registra, compressione automatica, player integrato con controlli tastiera/tasti multimediali.
   - **Note vocali & Audio:** registrazione microfono inline (gestione sicura di interruzioni/chiamate/background conservando quanto registrato), rinomina, player inline play/pausa, allega file audio esistenti.
   - **Documenti generici:** file picker, apertura in app esterne (`open_filex`), condivisione.
3. **Schermata centralizzata "Foto e file":**
   - Vista unificata di tutti gli allegati dei planner: filtri per tipo (Foto / Documenti / Audio / Video), ricerca per nome, filtro per date e planner.
   - Selezione multipla (long press / `Ctrl+clic` / `Shift+clic`), rinomina, salto diretto ("Vai al giorno"), eliminazione selettiva (solo giorno corrente vs tutti i giorni in cui compare).

---

### Fase 4 — Strumenti di Produttività & Ricerca
1. **Copia flessibile (con "Annulla azione" entro 60s):**
   - Copia intera settimana nella settimana successiva.
   - Copia intera settimana in mesi selezionati.
   - Copia singolo giorno in altri giorni della settimana corrente o nello stesso giorno della settimana nei mesi futuri.
   - **Copia flessibile:** selezione di giorni specifici in qualsiasi mese.
   - **Copia in un altro planner:** selezione giorni origine (i giorni vuoti vengono saltati), planner e settimana destinazione, modalità *Aggiungi alla fine* o *Sostituisci*, opzione *Includi orari*.
2. **Sposta attività non completate:**
   - Seleziona un giorno con attività non spuntate e spostale (con i relativi orari) al giorno successivo o a una data scelta, con annullamento sicuro.
3. **Ripeti testo (tracciamento intelligente):**
   - Inserimento testo ricorrente: ogni giorno, giorni della settimana (con cadenza ogni 1, 2, 3+ settimane), giorni del mese (31 = ultimo giorno del mese), una volta all'anno, durata da 1 settimana a 1 anno (anche a cavallo del nuovo anno).
   - Elenco centralizzato dei testi ripetuti con: **Modifica su tutti i giorni** (preservando i giorni modificati manualmente), **Modifica date**, **Riordina con drag**, **Elimina da tutti i giorni / solo giorni mostrati**.
4. **Cancellazione massiva:**
   - Cancella giorni specifici della settimana corrente, giorni della settimana nei mesi scelti (es. tutti i lunedì), o interi mesi.
5. **Ricerca full-text:**
   - Ricerca nei testi dei fogli, nei nomi di foto/allegati e nel testo riconosciuto dalla scrittura a mano; gestione cronologia ricerche recenti; apertura immediata del giorno/nota corrispondente.

---

### Fase 5 — Blocchi Note & Note
- Creazione e gestione di **Blocchi note multipli** indipendenti dai planner.
- Gestione note: creazione, modifica, **fissa in alto (pin)**, selezione multipla ed eliminazione, **ordinamento** (più recenti, più vecchie, A-Z, Z-A, per colore), assegnazione colore/tonalità.
- **Layout a 2 colonne su schermi grandi/tablet/pieghevoli** (elenco note affiancato alla nota aperta, disattivabile dalle impostazioni layout).
- Stesso editor rich text + checklist + allegati + scrittura a mano + esportazione nota come PDF.

---

### Fase 6 — Sveglie, Notifiche & Promemoria
- Creazione promemoria dalla schermata dedicata **oppure selezionando un testo direttamente su un foglio** (icona sveglia nel menu contestuale) + opzione **"Inserisci anche nel planner"** (con eliminazione granulare: *Elimina solo questo avviso* / *Solo il prossimo* / *Testo e tutti i suoi avvisi*).
- Due modalità distinte:
  - **Notifica standard** (suono e vibrazione configurabili).
  - **Sveglia (`Alarm`)** con `SCHEDULE_EXACT_ALARM` / `USE_FULL_SCREEN_INTENT`: suona con la suoneria sveglia del telefono e **vibra anche in modalità silenziosa**.
- **Ricorrenze personalizzabili:** Una volta, Giornaliera, Settimanale, Mensile, Annuale + schermata *"Opzioni di ripetizione"* per creare cadenze personalizzate (**ogni X giorni**, **ogni X mesi**) e rimuovere le opzioni inutilizzate.
- Ripristino automatico al riavvio (`RECEIVE_BOOT_COMPLETED`) e guida/scorciatoia per ottimizzazione batteria e avvio automatico OEM.

---

### Fase 7 — Esportazione PDF/Immagini, Stampa, Backup & Sicurezza
1. **Esporta come PDF o Immagine & Stampa:**
   - Scelta intervallo: settimana corrente, oggi, giorno specifico dal calendario, mesi selezionati o date custom.
   - Scelta impaginazione: **1 foglio / 2 fogli / 7 fogli per pagina**.
   - **Paginazione intelligente senza tagli:** con 1 o 2 fogli il testo lungo prosegue nelle pagine successive; con 7 fogli e stampa settimana i giorni con molto contenuto escono per intero nelle pagine subito dopo la settimana.
   - Opzione **"Salta le pagine vuote"**, condivisione immagine del planner e stampa diretta su stampante di rete (`printing`).
2. **Backup locale esportabile/importabile:**
   - Esportazione in formato standard compatto **oppure formato leggibile JSON**.
   - Opzione **"Proteggi con una password"** (archivio ZIP cifrato AES apribile anche da PC con 7-Zip).
   - In importazione: riconoscimento automatico formato, prompt password se protetto, opzione **"Ripristina le preferenze utente"** (colori, tema, font, lingua), controllo preventivo spazio di archiviazione su dispositivo.
3. **Sicurezza Biometrica:**
   - Blocco dell'app all'apertura con **impronta digitale / biometria / PIN di sistema** (`local_auth`).

---

### Fase 8 — Widget Home Screen Android (4 formati)
Implementati tramite `home_widget` + 4 `AppWidgetProvider` nativi Kotlin (basati sui layout di `apktool_base/res/layout/`):
1. **Settimana** (`news_widget`, 180×250dp+, ridimensionabile, con supporto frecce e stato/avviso).
2. **Giorno (piccolo)** (`umafolhapequena`, 110×110dp+, ridimensionabile).
3. **Giorno (largo)** (`folhaquatroporum`, 250×40dp+, ridimensionabile).
4. **Giorno (grande)** (`duas_folhas_layout`, 180×110dp+, ridimensionabile).
- **Configurazione per singolo `appWidgetId`:** ogni widget può mostrare il planner aperto nell'app, un planner specifico, un blocco note, una nota specifica o la nota più recente.
- **Personalizzazione indipendente:** colori dedicati (intestazione, foglio, sfondo) o ereditati dall'app, dimensione carattere del widget, **frecce prev/next** attivabili/disattivabili per sfogliare giorni e settimane dalla schermata Home.

---

## 4. Fase 9 — Integrazioni Esterne & Funzioni Avanzate (Fuori Scope Attuale — Da Implementare in Futuro)

> [!NOTE]
> Questa sezione documenta in dettaglio le funzionalità della Fase 9 per riferimento futuro. **Non fa parte dello scope di implementazione attuale** (che copre le **Fasi 1 → 8**).

### 9.1 Festività per Paese
- Importazione delle festività e ricorrenze nazionali (via dataset locale/API pubblica o Google Calendar pubblico festività) selezionando paese, planner settimanale e anni.
- **Aspetto sulle pagine:** colorazione dedicata dell'intestazione della pagina (con priorità sulle altre intestazioni, inclusa l'evidenziazione di oggi), supporto opzionale in modalità scura, avviso di basso contrasto rispetto ai colori scelti, e stile/evidenziazione configurabile per il nome della festività in cima al foglio.
- **Rimozione pulita:** rimozione di tutte le festività importate preservando eventuali festività modificate manualmente dall'utente.

### 9.2 Integrazione Calendari (Dispositivo + Google Calendar)
- **Calendari locali del dispositivo (`device_calendar_plus`: Samsung Calendar, Outlook, Exchange):**
  - Modalità **Copia una volta** (planner modificabile liberamente; re-importazione sovrascrive).
  - Modalità **Aggiornamento live (sola lettura)** con possibilità di scollegare ("Non aggiornare più") per trasformare il planner in modificabile mantenendo i dati.
  - Guida integrata per l'attivazione della sincronizzazione calendario in Outlook.
- **Google Calendar (via OAuth personale / `googleapis`):**
  - **Importa una volta:** singolo calendario, tutti i calendari in un unico planner oppure un planner separato per ciascun calendario.
  - **Specchio in tempo reale bidirezionale:** creazione, modifica ed eliminazione di eventi direttamente dalle righe del planner, con supporto completo per:
    - Eventi ricorrenti (modifica/elimina *Questo evento*, *Questo e gli eventi successivi*, *Tutti gli eventi*).
    - Colori degli eventi (sfondo colorato, solo testo colorato o disattivati) con palette Google Calendar.
    - Orario di fine opzionale sulla riga sotto l'orario di inizio, fuso orario, luogo, descrizione, compleanni, invitati, link videoconferenza Google Meet e promemoria predefiniti/personalizzati.
    - Foto allegate agli eventi con 3 modalità di visualizzazione (solo icona, riga con conteggio, o ogni foto su riga a sé).
    - Coda modifiche offline e schermata di risoluzione conflitti (*La tua versione* vs *Versione in Google Calendar*).

### 9.3 Backup Cloud, Sync Multi-Dispositivo & Condivisione
- **Backup automatico cloud:** salvataggio automatico periodico su **Google Drive personale** (o backend proprio/self-hosted) con elenco backup per data e ripristino completo.
- **Sincronizzazione in tempo reale multi-dispositivo:**
  - Indicatore di stato nella barra superiore (nuvola attiva / nuvola barrata offline con accodamento locale delle modifiche).
  - Flussi sicuri di attivazione con barra di avanzamento e annullamento: **Unisci** (mantiene modifiche locali + cloud), **Cancella e scarica**, **Cancella i dati del cloud e invia di nuovo**, con backup preventivo automatico prima della sostituzione.
- **Condivisione planner e blocchi note:**
  - Invito tramite e-mail (anche se il destinatario non ha ancora attivato la sync) con ruoli **Proprietario**, **Editor** e **Lettore**.
  - Modalità *"Ricevi planner condivisi"* in sola lettura senza dover attivare la sync bidirezionale, oltre a funzioni di **Blocco/Sblocco** utenti.

### 9.4 Funzioni IA (BYOK — Bring Your Own Key, senza limiti giornalieri)
- **Riassumi con l'IA:** riepilogo rapido di un giorno, settimana (corrente, precedente o successiva), mese o intero blocco note, includendo un focus sulle attività non completate dei giorni precedenti. Viene inviato esclusivamente il testo (e il testo riconosciuto dalla calligrafia), mai immagini o file binari.
- **Scrivi con l'IA (testo o dettatura vocale):**
  - Inserimento testuale o tramite microfono (`speech_to_text`) in linguaggio naturale (es. *"dentista domani alle 9, pagare bolletta venerdì, spesa: latte, pane e uova"*).
  - Conversione in voci strutturate con **schermata di anteprima editabile riga per riga** (testo, giorno, ora, formato *Automatico* / *Caselle di controllo* / *Elenco puntato* / *Testo semplice*) e inserimento nel planner settimanale con possibilità di annullamento (Undo).
- **Provider configurabile dall'utente:** supporto alla propria chiave API (Gemini, Claude, OpenAI) o modello locale (Ollama), senza quote artificiali imposte dall'app.

---

## 5. Strategia di Verifica
- **Test automatici (Flutter):** unit e widget test su persistenza atomica, Quill Delta, `RepeatedTextRule`, spostamento attività non completate, calendari secondari, serializzazione/cifratura backup ZIP/JSON, algoritmo paginazione PDF.
- **Verifica su dispositivo reale (Samsung Galaxy S23 Ultra — `RFCW20JMKGW` via ADB):**
  - Scrittura **S Pen** vs dito e riconoscimento ML Kit Digital Ink.
  - **Sveglie esatte** a schermo spento e in modalità silenziosa.
  - **4 Widget Home Screen** su One UI (ridimensionamento, frecce navigazione, colori indipendenti).
  - Allegati (note vocali, foto, video, documenti), esportazione PDF/stampa, backup cifrato con password e blocco biometrico.
