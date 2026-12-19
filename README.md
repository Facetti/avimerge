# avimerge

Bash-Skript, um mehrere Videoteile (z. B. AVI-Dateien) mit `ffmpeg`
(concat demuxer) zu einem Film zusammenzufügen – optional mit Umwandlung
nach MP4/H.264.

## Funktionen

- Interaktives Sortieren, Verschieben, Tauschen und Entfernen von Einträgen
- Ohne Interaktion bei Angabe einer Ausgabedatei `-o` 
- Optional Umwandlung nach MP4 (H.264-Video, AAC-Audio)

## Voraussetzungen

- Linux, bash
- ffmpeg (optional mit h264_rkmpp Hardwareencoder)
- ffprobe (optional für die Bestimmung der Encodingparamter)
  
## Verwendung

    ./avimerge.sh [-c] [-d] [-p] [-o ausgabe] teil1.avi teil2.avi ...

| Option | Bedeutung |
|--------|-----------|
| `-o DATEI` | Name der Ausgabedatei; Verarbeitung in Parameter-Reihenfolge |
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

## Beispiele

    # interaktiv: Reihenfolge bearbeiten, Ausgabenamen bestätigen
    ./avimerge.sh film_cd1.avi film_cd2.avi

    # vollautomatisch, Reihenfolge wie angegeben
    ./avimerge.sh -o film.avi film_cd1.avi film_cd2.avi

    # vollautomatisch, Umwandlung nach MP4, Originale löschen, ohne Ausgaben
    ./avimerge.sh -c -d -v -o film.mp4 film_cd1.avi film_cd2.avi

## Lizenz

MIT
