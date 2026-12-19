# avimerge

Bash-Skript, um mehrere Videoteile (z. B. AVI-Dateien) mit `ffmpeg`
(concat demuxer) zu einem Film zusammenzufügen – optional mit Umwandlung
nach MP4/H.264.

## Funktionen

- Dateien werden als Parameter übergeben
- Interaktives Sortieren, Verschieben, Tauschen und Entfernen von Einträgen
- Ausgabedatei per `-o` oder editierbarer Vorschlag (gemeinsamer Dateinamenanfang)
- Mit `-o` läuft das Skript ohne jede Interaktion: Die Dateien werden in der
  Reihenfolge der Parameter verarbeitet, eine vorhandene Ausgabedatei wird
  ohne Rückfrage überschrieben
- `-c`: Umwandlung nach MP4 (H.264-Video, AAC-Audio); wenn verfügbar mit
  RKMPP-Hardwareencoding, sonst mit `libx264`
- Die Encoder-Parameter werden per `ffprobe` aus der ersten Datei bestimmt
  (Audio-Bitrate, Samplerate, Kanäle, Video-Bitrate, Framerate, Auflösung);
  Dateien ohne Tonspur werden ohne Audio umgewandelt
- `-d`: Originaldateien nach erfolgreichem Merge löschen
- `-p`: nur die `ffmpeg`-Aufrufe anzeigen, nichts ausführen

## Voraussetzungen

- Linux, bash
- ffmpeg
- ffprobe (gehört normalerweise zu ffmpeg; wird für `-c` zur Parameter-Erkennung
  benötigt, ohne `ffprobe` werden Standardwerte verwendet)

## Verwendung

    ./avimerge.sh [-c] [-d] [-p] [-o ausgabe] teil1.avi teil2.avi ...

| Option | Bedeutung |
|--------|-----------|
| `-o DATEI` | Name der Ausgabedatei; schaltet Dateilisten-Bearbeitung und Rückfragen ab, Verarbeitung in Parameter-Reihenfolge |
| `-c` | Nach MP4 mit H.264/AAC umwandeln statt nur zusammenfügen; Parameter werden aus der ersten Datei bestimmt |
| `-d` | Originaldateien nach erfolgreichem Merge löschen |
| `-p` | Nur die `ffmpeg`-Aufrufe anzeigen, nichts ausführen und nichts löschen |
| `-v` | Verbose aus: keinerlei Ausgaben (auch keine Fehler), nur der Exit-Code zeigt das Ergebnis |
| `-e` | Nur Fehler anzeigen |
| `-h` | Hilfe |

Befehle in der interaktiven Sortierung:

| Befehl | Wirkung |
|--------|---------|
| `Enter` | Reihenfolge übernehmen |
| `m N Z` | Eintrag N an Position Z verschieben |
| `t N M` | Einträge N und M tauschen |
| `d N` | Eintrag N aus der Liste entfernen |
| `s` | natürlich sortieren |
| `r` | Reihenfolge umkehren |
| `q` | Abbrechen |

## Hinweise zu `-p`

Ohne `-o` läuft der normale Ablauf (Sortierung, Ausgabedatei,
Überschreibabfrage) wie gewohnt durch, damit die Reihenfolge stimmt. Mit `-o`
entfällt er. Statt `ffmpeg` zu starten, werden anschließend die
Kommandozeilen und die Concat-Liste ausgegeben. Mit `-c` werden zusätzlich
die erkannten Parameter der ersten Datei sowie der Hardware-Aufruf und der
Software-Fallback angezeigt. Es wird nichts geschrieben und nichts gelöscht,
auch `-d` bleibt wirkungslos.

## Hinweise zu `-v` und `-e`

Ohne `-o` bleiben die interaktive Sortierung und die Abfragen (Ausgabedatei,
Überschreiben) auch mit `-v`/`-e` sichtbar, sonst wäre das Skript nicht
bedienbar. Mit `-o` läuft es komplett ohne Interaktion und damit auch
vollständig still. Die Hilfe (`-h`) und die Anzeige von `-p` werden nicht
unterdrückt. Werden `-v` und `-e` zusammen angegeben, gilt `-v`.

## Beispiele

    # interaktiv: Reihenfolge bearbeiten, Ausgabenamen bestätigen
    ./avimerge.sh film_cd1.avi film_cd2.avi

    # vollautomatisch, Reihenfolge wie angegeben
    ./avimerge.sh -o film.avi film_cd1.avi film_cd2.avi

    # vollautomatisch, Umwandlung nach MP4, Originale löschen, ohne Ausgaben
    ./avimerge.sh -c -d -v -o film.mp4 film_cd1.avi film_cd2.avi

## Lizenz

MIT
