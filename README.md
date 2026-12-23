<p align="center"><img src="logo.png" width="96" alt="vm technology"></p>
<h1 align="center">VM Proxmox Toolkit</h1>
<p align="center">Controllo di un nodo o di un cluster Proxmox VE: backup, snapshot dimenticati, storage, dischi, servizi. Un solo script, sola lettura, report HTML a semaforo.</p>
<p align="center"><a href="https://github.com/Mivenner/vm-proxmox-toolkit/actions/workflows/test.yml"><img src="https://github.com/Mivenner/vm-proxmox-toolkit/actions/workflows/test.yml/badge.svg" alt="Test"></a> <a href="LICENSE"><img src="https://img.shields.io/badge/licenza-MIT-blue.svg" alt="Licenza MIT"></a></p>

---

> **Anteprima (versione 1.0.2): non ancora provato su un nodo Proxmox reale.**
>
> - Lo script è stato sviluppato e collaudato contro risposte simulate dell'API di Proxmox VE (cartella `tests/`), non ancora su un'installazione vera.
> - È in sola lettura (usa solo `pvesh get` e la lettura dei file in `/etc/pve`), quindi non può modificare o danneggiare il nodo; il rischio residuo è un controllo che riporti un dato sbagliato o "non verificabile".
> - Se lo provi su un nodo vero, segui la [checklist di prova](#checklist-di-prova-su-un-nodo-vero) qui sotto e segnala i risultati: è il passo che manca per uscire dall'anteprima.

## Uso rapido

Sul nodo Proxmox VE, come root:

```bash
curl -fsSLO https://github.com/Mivenner/vm-proxmox-toolkit/releases/download/v1.0.2/vm-pve-check.sh
curl -fsSLO https://github.com/Mivenner/vm-proxmox-toolkit/releases/download/v1.0.2/vm-pve-check.sh.sha256
sha256sum -c vm-pve-check.sh.sha256
chmod +x vm-pve-check.sh
./vm-pve-check.sh
```

Il risultato compare a schermo e viene salvato in `./pve-check/` come HTML e JSON. In un cluster basta lanciarlo su un nodo: controlla tutti i nodi accesi.

### Vedere il report dal browser

`--serve` pubblica **solo il report HTML corrente** via web, **solo su localhost** di default (`127.0.0.1`, porta 8080) e sempre con autenticazione: lo script stampa utente `report` e un token generato (oppure usa `VMPVE_SERVE_TOKEN`, minimo 16 caratteri). JSON, report storici e altri file della cartella non vengono serviti. Per vederlo dal proprio computer senza esporlo in rete, usare un tunnel SSH:

```bash
# sul nodo
./vm-pve-check.sh --serve
# sul proprio computer
ssh -L 8080:127.0.0.1:8080 root@<nodo>
# poi aprire http://127.0.0.1:8080/
```

> **Attenzione:** il report contiene nomi dei guest, backup e storage. Il token è richiesto anche su localhost, ma HTTP non lo cifra: `--bind 0.0.0.0` va usato solo con tunnel SSH o VPN, mai come esempio normale su rete non fidata. Lo script stampa un avviso ben visibile quando il bind non è locale. Per `--serve` serve `python3` sul nodo.

## Cosa controlla

| Area | Controlli |
|---|---|
| Cluster e nodi | quorum, nodi non raggiungibili, RAM, disco di sistema, servizi Proxmox essenziali, SMART e usura degli SSD, aggiornamenti in attesa |
| Storage | storage non attivi, spazio usato (attenzione dall'80%, critico dal 90%) |
| VM e container | guest bloccati (lock), snapshot più vecchi di 30 giorni, guest accesi senza avvio automatico |
| Backup | job attivi, guest fuori da ogni job, guest senza backup, ultimo backup più vecchio di 7 giorni, verifiche fallite su Proxmox Backup Server, backup con errori nell'ultima settimana, backup di guest eliminati |

Se una chiamata all'API fallisce o risponde in modo illeggibile, il controllo interessato compare come voce gialla **"non verificabile"** invece di sparire o dare un falso verde: un report verde significa che ogni controllo è stato davvero eseguito.

Il report contiene anche una tabella con tutti i guest: stato, avvio automatico, numero di snapshot, data e dimensione dell'ultimo backup.

## Opzioni

```
    --giorni-backup N    soglia per "backup vecchio" (default 7)
    --giorni-snapshot N  soglia per "snapshot dimenticato" (default 30)
-o, --out DIR            cartella del report (default ./pve-check)
-c, --cliente NOME       cliente o sede
-t, --tecnico NOME       tecnico
    --json               solo JSON su stdout
-q, --quiet              nessun output
    --serve [PORTA]      pubblica solo il report HTML con token (default 8080, solo localhost; richiede python3)
    --bind INDIRIZZO     indirizzo di ascolto per --serve (default 127.0.0.1; token sempre richiesto)
```

## Requisiti

- Esecuzione come **root** su un nodo Proxmox VE 7, 8 o 9.
- `bash` 4 o successivo, `pvesh` e `pveversion` (presenti su ogni nodo PVE).
- `perl` con il modulo `JSON::PP` o `JSON` (presente su ogni nodo PVE; se manca, lo script si ferma con errore invece di dare un falso verde).
- `python3` **solo** per `--serve` (non serve per il controllo né per i report HTML/JSON).
- Nessun pacchetto da installare per il controllo: usa solo ciò che è già sul nodo.

La CI collauda lo script su Debian 12 e 13, cioè le basi di Proxmox VE 8 e 9. **Proxmox VE 7 (Debian 11) è dichiarato supportato ma non è coperto dalla CI**: su PVE 7 la prova manuale della checklist qui sotto è particolarmente importante.

## Automazione

Codice di uscita: `0` verde, `1` giallo, `2` rosso, `3` errore. Con cron, ogni mattina alle 7:

```
0 7 * * * /usr/local/bin/vm-pve-check.sh -q -o /var/lib/pve-check || logger -t pve-check "stato non verde"
```

## Come funziona

Usa solo ciò che è già sul nodo: `pvesh` per interrogare l'API in lettura e `perl` per leggere le risposte. Snapshot e avvio automatico vengono letti dai file in `/etc/pve`, così non serve una chiamata per ogni guest. Tutti i dati che arrivano dall'API sono codificati prima di entrare nel JSON e nell'HTML del report. Nessun pacchetto da installare.

## Checklist di prova su un nodo vero

Obiettivo: confermare che i dati del report coincidono con ciò che mostra l'interfaccia di Proxmox VE. Lo script è in sola lettura, quindi la prova può essere fatta su un nodo in produzione, meglio se in un momento tranquillo.

### Preparazione

- [ ] Annotare la versione del nodo (`pveversion`) e dello script (`./vm-pve-check.sh --version`).
- [ ] Aprire l'interfaccia web di Proxmox VE per i confronti: elenco guest, Datacenter → Backup, Datacenter → Storage, riepilogo di ogni nodo.

### Singolo nodo

- [ ] Eseguire `./vm-pve-check.sh` e annotare il codice di uscita (`echo $?`): 0 verde, 1 giallo, 2 rosso.
- [ ] Guest: il numero di VM/container accesi, spenti e template nel report coincide con l'elenco nell'interfaccia; nomi, nodi e stati nella tabella sono corretti.
- [ ] Backup: per 2–3 guest a campione, la data dell'ultimo backup nel report coincide con il contenuto dello storage di backup; un guest senza backup (se esiste) risulta critico.
- [ ] Storage: le percentuali di uso coincidono con l'interfaccia (o con `df -h` / `zpool list`); uno storage non attivo risulta critico.
- [ ] Snapshot: gli snapshot segnalati come vecchi esistono davvero e hanno quell'età (VM → Snapshot); nessun falso positivo.
- [ ] Servizi e dischi: i servizi essenziali risultano in esecuzione come in `systemctl status pvedaemon pveproxy pvestatd`; lo stato SMART coincide con `smartctl -H` su un disco a campione.
- [ ] JSON valido: `./vm-pve-check.sh --json | python3 -m json.tool` non dà errori.
- [ ] `--serve`: il report si apre dal proprio computer tramite tunnel SSH; senza tunnel, la porta non è raggiungibile dall'esterno.
- [ ] Soglie: `./vm-pve-check.sh --giorni-backup 1` segnala come vecchi i backup di più di un giorno.

### Cluster (se disponibile)

- [ ] Eseguire lo script su un solo nodo: compaiono tutti i nodi accesi e il quorum risulta presente.
- [ ] Uno storage condiviso (PBS, NFS, Ceph) è contato una sola volta, non una per nodo.
- [ ] Un nodo spento o scollegato (se presente, o simulabile scollegando la rete di corosync in un ambiente di prova) risulta critico come "non raggiungibile".
- [ ] Ripetere l'esecuzione da un secondo nodo: i risultati sono coerenti con la prima.

### Come segnalare i risultati

Aprire una segnalazione (issue) sul repository indicando:

- versione di Proxmox VE (`pveversion`), versione dello script (`--version`), singolo nodo o cluster (e quanti nodi);
- comando eseguito e codice di uscita;
- per ogni differenza rispetto all'interfaccia: cosa dice il report e cosa mostra Proxmox VE;
- se utile, il file JSON del report **con i dati sensibili rimossi** (nomi di clienti, guest e indirizzi): il report contiene nomi di guest, backup e storage, non va allegato in chiaro a una segnalazione pubblica.

## Limiti

- Dice che i backup **esistono e sono recenti**, non che si ripristinano. Un ripristino di prova ogni tanto resta l'unica verifica vera.
- I nodi spenti o non raggiungibili vengono segnalati ma non controllati.
- Non modifica nulla: niente clonazioni, conversioni o pulizie automatiche in questa versione.
- Per installare applicazioni e fare il post-installazione del nodo c'è già [Proxmox VE Helper-Scripts](https://github.com/community-scripts/ProxmoxVE); questo strumento fa un'altra cosa, il controllo periodico.

## Test

```bash
bash tests/run.sh
```

La suite prova lo script contro un `pvesh` simulato (`tests/mock/`) in cinque scenari: con problemi, sano, con caratteri speciali nei dati dei guest (codifica JSON/HTML) e con sotto-chiamate API fallite (voci "non verificabile", mai un falso verde); verifica anche SMART UNKNOWN non verde, storage condiviso dichiarato, bind di default/autenticazione di `--serve`, percorso unico servito e avviso di esposizione. La CI esegue la suite su Debian 12 e 13 (basi di Proxmox VE 8 e 9) e il controllo `shellcheck`.

## Licenza

MIT: vedi il file [LICENSE](LICENSE). Le modifiche per versione sono nel [CHANGELOG](CHANGELOG.md).

Altri strumenti vm technology per Linux: [Health Check](https://github.com/Mivenner/vm-linux-health-check) · [Network Check](https://github.com/Mivenner/vm-network-check) · [Server Setup](https://github.com/Mivenner/vm-server-setup) · [Proxmox Toolkit](https://github.com/Mivenner/vm-proxmox-toolkit)
