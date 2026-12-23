# Changelog

Tutte le modifiche rilevanti di VM Proxmox Toolkit. Il formato segue [Keep a Changelog](https://keepachangelog.com/it/1.1.0/) e il versionamento è semantico.

## [1.0.2] - 2026-12-23

Anteprima: non ancora provato su un nodo Proxmox reale. Release GitHub marcata pre-release/anteprima, non Latest stabile; resta da provare su nodo vero (vedi checklist nel README).

### Correzioni

- `--serve` più sicuro: bind di default `127.0.0.1`, autenticazione Basic con token sempre richiesta anche su localhost, solo report HTML corrente servito (niente directory listing, JSON o report storici), porta/bind validati. Con bind non locale avvisa che HTTP non cifra il token e consiglia tunnel SSH o VPN.
- SMART `UNKNOWN` o non riportato è giallo "non verificabile", mai OK.
- Storage condiviso contato una volta e dichiarato con nodo di lettura; dati incoerenti tra nodi segnalati.
- Contenuto backup/PBS con timeout esplicito di 120 secondi; timeout/errore dichiarato non verificabile.
- Voci INFO conteggiate in console, HTML e JSON e dichiarate nel testo semaforo senza cambiarne il colore.
- Installazione README dalla Release versionata con verifica SHA256, non curl da `main` senza checksum; mock con nome cluster fittizio generico.
- Codifica coerente dei dati dell'API: in `extra_json()`/`extra_html()` anche tipo e stato dei guest passano da `json_esc`/`html_esc`, e i campi numerici del JSON sono accettati solo se davvero numerici.
- `html_esc` corretto su bash 5.2 e successivi: la sostituzione `${s//</&lt;}` produceva `<lt;` in silenzio per via di `patsub_replacement`; ora usa `sed`.
- Sotto-chiamate API fallite mai silenziose: stato del nodo, servizi, dischi, aggiornamenti, storage, elenco guest, job di backup, contenuti di backup ed esiti dei backup producono una voce gialla "non verificabile" invece di nessuna voce o di un OK di default; gli OK di copertura, snapshot e backup falliti sono soppressi quando una lettura necessaria è fallita. Anche le configurazioni guest illeggibili in `/etc/pve` sono segnalate.
- Versione allineata a 1.0.2 in script e README.

### Aggiunte

- File `LICENSE` con licenza MIT (copyright vm technology, 2026) e riferimento alla licenza nell'intestazione dello script.
- `.gitignore` per la cartella dei report `pve-check/`.
- README: badge CI e licenza, riquadro "Anteprima" strutturato, sezione Requisiti completa (`python3` richiesto solo per `--serve`; Proxmox VE 7 dichiarato supportato ma non coperto dalla CI, che gira su Debian 12/13 cioè PVE 8/9), checklist di prova su un nodo vero per singolo nodo e cluster, con le modalità di segnalazione dei risultati.
- Test: scenario `speciali` (virgolette, `<` e `&` in nome, tipo e stato guest: JSON valido e HTML codificato), scenario `parziale` (sotto-chiamate dischi/aggiornamenti/task fallite: avvisi "non verificabile", codice 1) e prove di `--serve` simulato e reale (401 senza/con token errato, 200 con token, 404 per altri file, default localhost, avviso bind esposto) e scenario SMART UNKNOWN.

## [1.0.1] - 2026-11-14

### Correzioni

- Lo script si ferma con errore se manca il modulo JSON di perl, invece di produrre un report verde senza dati.

## [1.0] - 2026-11-14

### Aggiunte

- Prima versione: controllo in sola lettura di un nodo o cluster Proxmox VE (cluster e nodi, storage, VM e container, backup) con report HTML/JSON a semaforo, codici di uscita per l'automazione e pubblicazione del report via `--serve`.
- Suite di test contro risposte simulate dell'API (`tests/`) e CI su Debian 12 e 13 con `shellcheck`.
