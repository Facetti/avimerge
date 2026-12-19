# avimerge

Bash-Skript, um mehrere Videoteile (z. B. AVI-Dateien) mit `ffmpeg`
(concat demuxer) zu einem Film zusammenzufügen – optional mit Umwandlung
nach MP4/H.264.

## Funktionen

- Dateien werden als Parameter übergeben
- Interaktives Sortieren, Verschieben, Tauschen und Entfernen von Einträgen
- Ausgabedatei per `-o` oder editierbarer Vorschlag (gemeinsamer Dateinamenanfang)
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
| `-o DATEI` | Name der Ausgabedatei |
| `-c` | Nach MP4 mit H.264/AAC umwandeln statt nur zusammenfügen; Parameter werden aus der ersten Datei bestimmt |
| `-d` | Originaldateien nach erfolgreichem Merge löschen |
| `-p` | Nur die `ffmpeg`-Aufrufe anzeigen, nichts ausführen und nichts löschen |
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

Der normale Ablauf (Sortierung, Ausgabedatei, Überschreibabfrage) läuft
wie gewohnt durch, damit die Reihenfolge stimmt. Statt `ffmpeg` zu starten,
werden anschließend die Kommandozeilen und die Concat-Liste ausgegeben.
Mit `-c` werden zusätzlich die erkannten Parameter der ersten Datei sowie
der Hardware-Aufruf und der Software-Fallback angezeigt. Es wird nichts
geschrieben und nichts gelöscht, auch `-d` bleibt wirkungslos.

## Beispiele

    ./avimerge.sh film_cd1.avi film_cd2.avi
    ./avimerge.sh -c -d -o film.mp4 film_cd1.avi film_cd2.avi
    ./avimerge.sh -c -p film_cd1.avi film_cd2.avi

## Lizenz

MIT
