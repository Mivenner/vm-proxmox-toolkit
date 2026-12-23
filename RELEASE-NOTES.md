# VM Proxmox Toolkit 1.0.2 — anteprima

**Pre-release / anteprima: non ancora provato su un nodo Proxmox reale.** Non è la versione stabile Latest e non va presentato come prodotto collaudato su hardware reale.

Controllo in sola lettura di nodo o cluster Proxmox VE: quorum/nodi, servizi, dischi SMART, storage, guest, snapshot e backup, con report HTML/JSON a semaforo.

## Sicurezza e onestà

- `--serve` ascolta di default solo su `127.0.0.1`, richiede sempre autenticazione Basic con token generato (utente `report`) e serve solo il report HTML corrente: niente directory listing, JSON o report storici.
- Con `--bind` non locale lo script avvisa che HTTP non cifra il token: usare tunnel SSH o VPN.
- SMART `UNKNOWN` o non riportato è giallo "non verificabile", mai OK.
- Storage condiviso contato una volta, con nodo di lettura dichiarato e incoerenze tra nodi segnalate.
- Contenuto backup/PBS con timeout esplicito di 120 secondi; errori API dichiarati non verificabili, mai falsi verdi.
- Dati API codificati in HTML/JSON; voci INFO conteggiate e dichiarate.

## Download e verifica

Scaricare `vm-pve-check.sh` e `vm-pve-check.sh.sha256`, poi:

```bash
sha256sum -c vm-pve-check.sh.sha256
chmod +x vm-pve-check.sh
./vm-pve-check.sh
```

Eseguire come root su un nodo Proxmox VE. Lo script usa solo `pvesh get` e lettura di `/etc/pve`; `python3` serve solo per `--serve`.

Licenza MIT.
