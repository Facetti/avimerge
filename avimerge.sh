#!/usr/bin/env bash
#
# avimerge.sh - AVI-Teile mit ffmpeg (concat demuxer) zusammenfuegen
#
# Aufruf: avimerge.sh [-c] [-d] [-o ausgabe] teil1.avi teil2.avi ...
#

# Falls versehentlich mit sh/dash gestartet: mit bash neu starten
if [ -z "${BASH_VERSION:-}" ]; then
    if command -v bash >/dev/null 2>&1; then
        exec bash "$0" "$@"
    else
        echo "Fehler: Dieses Skript benoetigt bash." >&2
        exit 1
    fi
fi

set -u

usage() {
    cat <<EOF
Aufruf: ${0##*/} [-c] [-d] [-o ausgabedatei] datei1 datei2 [datei3 ...]

  -o DATEI   Name der Ausgabedatei (optional)
  -c         Umwandeln in MP4 mit H.264-Video (AAC-Audio) statt nur
             zusammenfuegen ohne Neukodierung
  -d         Originaldateien nach erfolgreichem Merge loeschen
  -h         Diese Hilfe

Ohne -o wird der gemeinsame Anfang der Dateinamen als Vorschlag
fuer die Ausgabedatei verwendet (editierbar).
EOF
    exit "${1:-1}"
}

# gemeinsamen Praefix aller Argumente ermitteln
common_prefix() {
    local prefix="$1" f
    shift
    for f in "$@"; do
        while [[ "${f:0:${#prefix}}" != "$prefix" ]]; do
            prefix="${prefix%?}"
            [[ -z "$prefix" ]] && break
        done
    done
    printf '%s' "$prefix"
}

# ---------- Parameter ----------
out=""
delete=0
convert=0
while getopts ":o:cdh" opt; do
    case "$opt" in
        o) out="$OPTARG" ;;
        c) convert=1 ;;
        d) delete=1 ;;
        h) usage 0 ;;
        :) echo "Option -$OPTARG benoetigt ein Argument." >&2; usage 1 ;;
        *) echo "Unbekannte Option: -$OPTARG" >&2; usage 1 ;;
    esac
done
shift $((OPTIND - 1))

files=("$@")

if (( ${#files[@]} < 2 )); then
    echo "Fehler: Mindestens zwei Dateien angeben." >&2
    usage 1
fi

for f in "${files[@]}"; do
    if [[ ! -f "$f" ]]; then
        echo "Fehler: '$f' nicht gefunden." >&2
        exit 1
    fi
done

if ! command -v ffmpeg >/dev/null 2>&1; then
    echo "Fehler: ffmpeg nicht installiert." >&2
    exit 1
fi

# Endung der Ausgabedatei je nach Modus
if (( convert )); then
    ext="mp4"
else
    ext="avi"
fi

# ---------- Interaktive Sortierung ----------
show_list() {
    echo
    echo "Aktuelle Reihenfolge:"
    local i
    for i in "${!files[@]}"; do
        printf '  %2d) %s\n' "$((i + 1))" "${files[$i]}"
    done
    echo
}

while true; do
    show_list
    echo "Befehle:"
    echo "  <Enter>   Reihenfolge uebernehmen"
    echo "  m N Z     Eintrag N an Position Z verschieben"
    echo "  t N M     Eintraege N und M tauschen"
    echo "  d N       Eintrag N aus der Liste entfernen"
    echo "  s         natuerlich sortieren (1,2,10)"
    echo "  r         Reihenfolge umkehren"
    echo "  q         Abbrechen"
    cmd="" a="" b=""
    read -r -p "> " cmd a b _

    n=${#files[@]}
    case "$cmd" in
        "")
            if (( n < 2 )); then
                echo "Mindestens zwei Eintraege werden benoetigt."
                continue
            fi
            break
            ;;
        q|Q)
            echo "Abgebrochen."
            exit 1
            ;;
        s)
            mapfile -t files < <(printf '%s\n' "${files[@]}" | sort -V)
            ;;
        r)
            tmp=()
            for (( i = n - 1; i >= 0; i-- )); do
                tmp+=("${files[$i]}")
            done
            files=("${tmp[@]}")
            ;;
        d)
            if [[ "$a" =~ ^[0-9]+$ ]] && (( a >= 1 && a <= n )); then
                if (( n <= 2 )); then
                    echo "Es muessen mindestens zwei Eintraege bleiben."
                else
                    echo "Entfernt: ${files[a-1]}"
                    rest=()
                    for (( i = 0; i < n; i++ )); do
                        (( i == a - 1 )) && continue
                        rest+=("${files[$i]}")
                    done
                    files=("${rest[@]}")
                fi
            else
                echo "Ungueltige Eingabe."
            fi
            ;;
        m)
            if [[ "$a" =~ ^[0-9]+$ && "$b" =~ ^[0-9]+$ ]] \
               && (( a >= 1 && a <= n && b >= 1 && b <= n )); then
                item="${files[a-1]}"
                rest=()
                for (( i = 0; i < n; i++ )); do
                    (( i == a - 1 )) && continue
                    rest+=("${files[$i]}")
                done
                files=("${rest[@]:0:b-1}" "$item" "${rest[@]:b-1}")
            else
                echo "Ungueltige Eingabe."
            fi
            ;;
        t)
            if [[ "$a" =~ ^[0-9]+$ && "$b" =~ ^[0-9]+$ ]] \
               && (( a >= 1 && a <= n && b >= 1 && b <= n )); then
                tmp="${files[a-1]}"
                files[a-1]="${files[b-1]}"
                files[b-1]="$tmp"
            else
                echo "Ungueltige Eingabe."
            fi
            ;;
        *)
            echo "Unbekannter Befehl."
            ;;
    esac
done

# ---------- Ausgabedatei ----------
if [[ -z "$out" ]]; then
    dir="$(dirname -- "${files[0]}")"
    names=()
    for f in "${files[@]}"; do
        names+=("$(basename -- "$f")")
    done
    prefix="$(common_prefix "${names[@]}")"

    # typische Trenner am Ende entfernen (z.B. "Film_CD" -> "Film")
    prefix="$(printf '%s' "$prefix" | sed -E 's/[[:space:]._-]*([Cc][Dd]|[Pp]art|[Tt]eil)?[[:space:]._-]*$//')"
    if [[ -z "$prefix" ]]; then
        prefix="merged"
    fi

    suggestion="$prefix.$ext"
    if [[ "$dir" != "." ]]; then
        suggestion="$dir/$suggestion"
    fi

    read -r -e -i "$suggestion" -p "Ausgabedatei: " out
    if [[ -z "$out" ]]; then
        echo "Keine Ausgabedatei angegeben." >&2
        exit 1
    fi
fi

if [[ -e "$out" ]]; then
    read -r -p "'$out' existiert bereits. Ueberschreiben? [j/N] " ans
    if [[ ! "$ans" =~ ^[jJyY]$ ]]; then
        echo "Abgebrochen."
        exit 1
    fi
fi

# ---------- Concat-Liste erzeugen ----------
list="$(mktemp --suffix=.txt)"
trap 'rm -f "$list"' EXIT

for f in "${files[@]}"; do
    abs="$(realpath -- "$f")"
    abs="${abs//\'/\'\\\'\'}"
    printf "file '%s'\n" "$abs" >> "$list"
done

echo
if (( convert )); then
    echo "Fuege ${#files[@]} Dateien zusammen und wandle um (H.264/AAC, MP4) -> $out"
else
    echo "Fuege ${#files[@]} Dateien zusammen -> $out"
fi
echo

if (( convert )); then
    if ffmpeg -f concat -safe 0 -i "$list" \
        -vf 'format=nv12' \
        -c:v h264_rkmpp -b:v 2M \
        -c:a aac -b:a 192k \
        -movflags +faststart \
        -y "$out"
    then
        echo "RKMPP-Hardwareencoding erfolgreich: $out"
    else
        echo "RKMPP fehlgeschlagen; starte Softwareencoding mit libx264." >&2
        rm -f "$out"

        ffmpeg -f concat -safe 0 -i "$list" \
            -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p \
            -c:a aac -b:a 192k \
            -movflags +faststart \
            -y "$out" || {
                echo "Auch das Softwareencoding ist fehlgeschlagen." >&2
                exit 1
            }
    fi
else
    ffmpeg -f concat -safe 0 -i "$list" -c copy -y "$out"
fi
rc=$?

if (( rc != 0 )); then
    echo "ffmpeg ist mit Fehler $rc beendet worden." >&2
    exit $rc
fi

echo
echo "Fertig: $out"

# ---------- Originale loeschen (-d) ----------
if (( delete )); then
    if [[ ! -s "$out" ]]; then
        echo "Ausgabedatei fehlt oder ist leer - Originale werden NICHT geloescht." >&2
        exit 1
    fi

    out_abs="$(realpath -- "$out")"
    echo
    echo "Loesche Originaldateien:"
    for f in "${files[@]}"; do
        f_abs="$(realpath -- "$f")"
        if [[ "$f_abs" == "$out_abs" ]]; then
            echo "  uebersprungen (ist die Ausgabedatei): $f"
            continue
        fi
        if rm -- "$f"; then
            echo "  geloescht: $f"
        else
            echo "  FEHLER beim Loeschen: $f" >&2
        fi
    done
fi

exit 0

