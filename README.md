# universal-clipboard-doctor

`ucd` gets macOS Universal Clipboard (copy on one Mac, paste on another) working again without guessing, and shows whether it works.

Sometimes copy and paste between two Macs stops while Universal Control and Handoff still look fine. Restarting the per-user agents behind the clipboard (`pboard`, `useractivityd`, `sharingd`) usually brings it back. `ucd` does that, checks the result, and lets you prove the transfer in both directions.

`ucd` works at user level only. It needs no `sudo` and never changes system settings, managed preferences or profiles. It prints no clipboard content except its own test marker.

## Install

```sh
brew install tioan/formulae/universal-clipboard-doctor
```

Or copy `ucd` to a directory on your `PATH`. It needs nothing but the zsh and tools that ship with macOS.

## Usage

| Command | What it does |
|---|---|
| `ucd` | Restarts `pboard`, `useractivityd` and `sharingd` (your own processes only; launchd starts them again), then checks that all three run as new processes. Exit 1 if not. The current clipboard content may be lost. |
| `ucd status [--last 10m]` | Read-only. Shows the Handoff settings (unset counts as on), Bluetooth and Wi-Fi, the three agents, and the clipboard transfers in the window: how often the other Mac pasted ours, how often we pasted the other's (with failures), and whether a remote clipboard is offered right now. Exit 1 if Handoff is off, an agent is missing or a transfer failed. |
| `ucd test` | Puts a marker `UC-TEST-<host>-<HHMMSS>` on the clipboard. |
| `ucd test --check` | Read-only. Reads the clipboard and reports whether it holds the other Mac's marker and how old it is. Exit 1 if not. Other content is never shown. |
| `ucd diag` | Read-only. Writes a report (system, Handoff, radios, agents, management state, system extensions, the last two hours of the clipboard log) to `$XDG_STATE_HOME/universal-clipboard-doctor/` (default `~/.local/state/universal-clipboard-doctor/`, mode 0700). |

A typical round:

1. On both Macs: `ucd`.
2. On Mac A: `ucd test`. Within two minutes on Mac B: `ucd test --check`.
3. The same the other way round.
4. On either Mac: `ucd status` shows both transfers.

A remote clipboard is offered for only about two minutes after the copy, so `test --check` notes when a marker is older than that.

If the agents run but nothing arrives, check that both Macs use the same Apple Account, have Bluetooth and Wi-Fi on and Handoff allowed (System Settings → General → AirDrop & Handoff), and attach the `ucd diag` report to a bug report.

## How it reads the log

`status` and `diag` read the unified log of `useractivityd`, category `pasteboard-server`, through `/usr/bin/log`:

- `Paste V2 Requested from remote`: the other Mac pasted our clipboard.
- `Requesting payload`: we pasted the other Mac's clipboard; the next `with fail: NO|YES` says whether it worked.
- `remote available update: YES|NO`: whether a remote clipboard is offered.

Apple's `<private>` redaction in these lines stays as it is.

## Development

```sh
zsh tests/run.zsh
```

The suite replaces every macOS command `ucd` calls with a stub on `PATH` (`UCD_LOG` points `ucd` at a fake `log`), so it changes nothing on the machine it runs on.

## License

MIT, see [LICENSE](LICENSE).

---

**Deutsch**

`ucd` bringt die macOS-Funktion „Universelle Zwischenablage“ (auf einem Mac kopieren, auf dem anderen einfügen) ohne Raten wieder zum Laufen und zeigt, ob sie geht.

Manchmal geht Kopieren und Einfügen zwischen zwei Macs nicht mehr, obwohl Universal Control und Handoff in Ordnung aussehen. Meist hilft es, die Dienste des Nutzers hinter der Zwischenablage neu zu starten (`pboard`, `useractivityd`, `sharingd`). `ucd` macht das, prüft das Ergebnis und weist die Übertragung in beide Richtungen nach.

`ucd` arbeitet nur auf Nutzerebene. Es braucht kein `sudo` und ändert nie Systemeinstellungen, verwaltete Einstellungen oder Profile. Es gibt keinen Inhalt der Zwischenablage aus, außer dem eigenen Merktext.

### Installation

```sh
brew install tioan/formulae/universal-clipboard-doctor
```

Oder `ucd` in ein Verzeichnis im `PATH` kopieren. Es braucht nur die zsh und Werkzeuge, die macOS mitbringt.

### Benutzung

| Befehl | Was er tut |
|---|---|
| `ucd` | Startet `pboard`, `useractivityd` und `sharingd` neu (nur die eigenen Prozesse; launchd startet sie wieder) und prüft, dass alle drei als neue Prozesse laufen. Exit 1, wenn nicht. Der aktuelle Inhalt der Zwischenablage kann verloren gehen. |
| `ucd status [--last 10m]` | Nur lesend. Zeigt die Handoff-Einstellungen (nicht gesetzt zählt als an), Bluetooth und WLAN, die drei Dienste und die Übertragungen im Zeitfenster: wie oft der andere Mac unsere eingefügt hat, wie oft wir seine eingefügt haben (mit Fehlschlägen) und ob gerade eine fremde Zwischenablage angeboten wird. Exit 1, wenn Handoff aus ist, ein Dienst fehlt oder eine Übertragung fehlschlug. |
| `ucd test` | Legt einen Merktext `UC-TEST-<host>-<HHMMSS>` in die Zwischenablage. |
| `ucd test --check` | Nur lesend. Liest die Zwischenablage und meldet, ob sie den Merktext des anderen Macs enthält und wie alt er ist. Exit 1, wenn nicht. Anderer Inhalt wird nie gezeigt. |
| `ucd diag` | Nur lesend. Schreibt einen Bericht (System, Handoff, Funk, Dienste, Verwaltung, Systemerweiterungen, die letzten zwei Stunden des Zwischenablage-Logs) nach `$XDG_STATE_HOME/universal-clipboard-doctor/` (Standard `~/.local/state/universal-clipboard-doctor/`, Modus 0700). |

Ein typischer Durchgang:

1. Auf beiden Macs: `ucd`.
2. Auf Mac A: `ucd test`. Innerhalb von zwei Minuten auf Mac B: `ucd test --check`.
3. Dasselbe umgekehrt.
4. Auf einem der Macs: `ucd status` zeigt beide Übertragungen.

Eine fremde Zwischenablage wird nur etwa zwei Minuten nach dem Kopieren angeboten; `test --check` weist darauf hin, wenn ein Merktext älter ist.

Laufen die Dienste, kommt aber nichts an: prüfen, dass beide Macs denselben Apple Account nutzen, Bluetooth und WLAN an sind und Handoff erlaubt ist (Systemeinstellungen → Allgemein → AirDrop & Handoff), und den Bericht von `ucd diag` einer Fehlermeldung beilegen.

### Wie es das Log liest

`status` und `diag` lesen das Unified Log von `useractivityd`, Kategorie `pasteboard-server`, über `/usr/bin/log`:

- `Paste V2 Requested from remote`: der andere Mac hat unsere Zwischenablage eingefügt.
- `Requesting payload`: wir haben die des anderen Macs eingefügt; das folgende `with fail: NO|YES` sagt, ob es klappte.
- `remote available update: YES|NO`: ob eine fremde Zwischenablage angeboten wird.

Apples Schwärzung `<private>` in diesen Zeilen bleibt, wie sie ist.

### Entwicklung

```sh
zsh tests/run.zsh
```

Die Tests ersetzen jeden macOS-Befehl, den `ucd` aufruft, durch eine Attrappe im `PATH` (`UCD_LOG` lässt `ucd` ein falsches `log` nutzen); auf dem Rechner, auf dem sie laufen, ändern sie nichts.

### Lizenz

MIT, siehe [LICENSE](LICENSE).
