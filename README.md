# avimerge

Bash-Skript, um mehrere Videoteile (z. B. AVI-Dateien) mit `ffmpeg`
(concat demuxer) zu einem Film zusammenzufügen – optional mit Umwandlung
nach MP4/H.264.

## Funktionen

- Dateien werden als Parameter übergeben
- Interaktives Sortieren, Verschieben, Tauschen und Entfernen von Einträgen
- Ausgabedatei per `-o` oder editierbarer Vorschlag (gemeinsamer Dateinamenanfang)
- `-c`: Umwandlung nach MP4 (H.264-Video, AAC-Audio)
- `-d`: Originaldateien nach erfolgreichem Merge löschen

## Voraussetzungen

- Linux, bash
- ffmpeg

## Verwendung

    ./avimerge.sh [-c] [-d] [-o ausgabe] teil1.avi teil2.avi ...

| Option | Bedeutung |
|--------|-----------|
| `-o DATEI` | Name der Ausgabedatei |
| `-c` | Nach MP4 mit H.264/AAC umwandeln statt nur zusammenfügen |
| `-d` | Originaldateien nach erfolgreichem Merge löschen |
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

    ./avimerge.sh film_cd1.avi film_cd2.avi
    ./avimerge.sh -c -d -o film.mp4 film_cd1.avi film_cd2.avi

## Lizenz

MIT
