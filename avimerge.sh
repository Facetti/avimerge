# avimerge.sh - AVI-Teile mit ffmpeg (concat demuxer) zusammenfuegen
#
# Aufruf: avimerge.sh [-c] [-d] [-p] [-v] [-e] [-o ausgabe] teil1.avi teil2.avi ...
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

# Ausgabestufe: 0 = normal, 1 = nur Fehler (-e), 2 = still (-v)
quiet=0

# Normale Meldung (nicht bei -e / -v)
msg() {
    (( quiet == 0 )) && printf '%s\n' "$*"
    return 0
}

# Fehlermeldung (nicht bei -v)
err() {
    (( quiet < 2 )) && printf '%s\n' "$*" >&2
    return 0
}

usage() {
    cat <<EOF
Aufruf: ${0##*/} [-c] [-d] [-p] [-v] [-e] [-o ausgabedatei] datei1 datei2 [datei3 ...]

  -o DATEI   Name der Ausgabedatei; schaltet alle Rueckfragen und die
             Bearbeitung der Dateiliste ab (Reihenfolge der Parameter)
  -c         Umwandeln in MP4 mit H.264-Video (AAC-Audio) statt nur
             zusammenfuegen ohne Neukodierung. Die Parameter (Audio-
             Bitrate, Samplerate, Kanaele, Video-Bitrate, Framerate,
             Aufloesung) werden aus der ersten Datei bestimmt.
  -d         Originaldateien nach erfolgreichem Merge loeschen
  -p         Nur die ffmpeg-Aufrufe anzeigen, nichts ausfuehren
  -v         Verbose aus: keinerlei Ausgaben (auch keine Fehler),
             nur der Exit-Code zeigt das Ergebnis
  -e         Nur Fehler anzeigen
  -h         Diese Hilfe

EOF
    exit "${1:-1}"
}

# Kommandozeile mit Shell-Quoting ausgeben (nur fuer -p)
print_cmd() {
    printf '  '
    printf '%q ' "$@"
    printf '\n'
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

# ---------- Stream-Analyse (ffprobe) ----------

# probe_val DATEI STREAM FELD  -> Wert oder leer ("N/A" wird zu leer)
probe_val() {
    local v
    v="$(ffprobe -v error -select_streams "$2" \
            -show_entries "stream=$3" -of default=nw=1:nk=1 "$1" 2>/dev/null \
         | head -n 1)"
    [[ "$v" == "N/A" ]] && v=""
    printf '%s' "$v"
}

# probe_fmt DATEI FELD -> Container-Wert
probe_fmt() {
    local v
    v="$(ffprobe -v error -show_entries "format=$2" \
            -of default=nw=1:nk=1 "$1" 2>/dev/null | head -n 1)"
    [[ "$v" == "N/A" ]] && v=""
    printf '%s' "$v"
}

# CRF je nach Aufloesung (Hoehe)
pick_crf() {
    local h="${1:-0}"
    if   (( h >= 1080 )); then echo 21
    elif (( h >= 720  )); then echo 20
    else                       echo 19
    fi
}

# Parameter aus der ersten Datei bestimmen
# setzt: HAS_AUDIO A_BR A_RATE A_CH V_BR V_FPS V_H V_PIX
analyze_first() {
    local f="$1" v
    HAS_AUDIO=0 A_BR="" A_RATE="" A_CH="" V_BR="" V_FPS="" V_H="" V_PIX=""

    if ! command -v ffprobe >/dev/null 2>&1; then
        err "Hinweis: ffprobe nicht gefunden - verwende Standardwerte."
        HAS_AUDIO=1
        return
    fi

    # Audio
    v="$(probe_val "$f" a:0 codec_name)"
    if [[ -n "$v" ]]; then
        HAS_AUDIO=1
        A_BR="$(probe_val "$f" a:0 bit_rate)"
        A_RATE="$(probe_val "$f" a:0 sample_rate)"
        A_CH="$(probe_val "$f" a:0 channels)"
    fi

    # Video
    V_BR="$(probe_val "$f" v:0 bit_rate)"
    V_H="$(probe_val "$f" v:0 height)"
    V_PIX="$(probe_val "$f" v:0 pix_fmt)"
    V_FPS="$(probe_val "$f" v:0 avg_frame_rate)"
    [[ "$V_FPS" == "0/0" ]] && V_FPS=""
    [[ -z "$V_FPS" ]] && V_FPS="$(probe_val "$f" v:0 r_frame_rate)"
    [[ "$V_FPS" == "0/0" ]] && V_FPS=""

    # Fehlende Video-Bitrate: Gesamtbitrate minus Audio
    if [[ -z "$V_BR" ]]; then
        local total
        total="$(probe_fmt "$f" bit_rate)"
        if [[ "$total" =~ ^[0-9]+$ ]]; then
            local a="${A_BR:-0}"
            [[ "$a" =~ ^[0-9]+$ ]] || a=0
            V_BR=$(( total - a ))
            (( V_BR <= 0 )) && V_BR=""
        fi
    fi

    # Fehlende Audio-Bitrate schaetzen
    if (( HAS_AUDIO )) && [[ ! "$A_BR" =~ ^[0-9]+$ ]]; then
        local ch="${A_CH:-2}"
        [[ "$ch" =~ ^[0-9]+$ ]] || ch=2
        A_BR=$(( ch * 64000 ))
        (( A_BR < 96000 )) && A_BR=96000
    fi
}

# Audio-Optionen fuer ffmpeg in Array AUDIO_OPTS schreiben
build_audio_opts() {
    AUDIO_OPTS=()
    if (( ! HAS_AUDIO )); then
        AUDIO_OPTS=(-an)
        return
    fi
    local br="${A_BR:-192000}"
    [[ "$br" =~ ^[0-9]+$ ]] || br=192000
    AUDIO_OPTS=(-c:a aac -b:a "$(( (br + 500) / 1000 ))k")
    [[ "$A_RATE" =~ ^[0-9]+$ ]] && AUDIO_OPTS+=(-ar "$A_RATE")
    [[ "$A_CH"   =~ ^[0-9]+$ ]] && AUDIO_OPTS+=(-ac "$A_CH")
}

# ---------- Parameter ----------
out=""
delete=0
convert=0
show=0

while getopts ":o:cdpveh" opt; do
    case "$opt" in
        o) out="$OPTARG" ;;
        c) convert=1 ;;
        d) delete=1 ;;
        p) show=1 ;;
        v) quiet=2 ;;
        e) (( quiet < 2 )) && quiet=1 ;;
        h) usage 0 ;;
        :) echo "Option -$OPTARG benoetigt ein Argument." >&2; usage 1 ;;
        *) echo "Unbekannte Option: -$OPTARG" >&2; usage 1 ;;
    esac
done
shift $((OPTIND - 1))
out_given="$out"

# ffmpeg-Loglevel und Ausgabeumleitung passend zur Ausgabestufe
case "$quiet" in
    0) FF_LOG=(-hide_banner -loglevel info -stats) ;;
    1) FF_LOG=(-hide_banner -loglevel error -nostats) ;;
    *) FF_LOG=(-hide_banner -loglevel quiet -nostats) ;;
esac

files=("$@")

if (( ${#files[@]} < 2 )); then
    err "Fehler: Mindestens zwei Dateien angeben."
    (( quiet == 0 )) && usage 1
    exit 1
fi

for f in "${files[@]}"; do
    if [[ ! -f "$f" ]]; then
        err "Fehler: '$f' nicht gefunden."
        exit 1
    fi
done

if ! command -v ffmpeg >/dev/null 2>&1; then
    err "Fehler: ffmpeg nicht installiert."
    exit 1
fi

# Endung der Ausgabedatei je nach Modus
if (( convert )); then
    ext="mp4"
else
    ext="avi"
fi

# ---------- Interaktive Sortierung ----------
# (bleibt immer sichtbar, sonst waere keine Bedienung moeglich)
show_list() {
    echo
    echo "Aktuelle Reihenfolge:"
    local i
    for i in "${!files[@]}"; do
        printf '  %2d) %s\n' "$((i + 1))" "${files[$i]}"
    done
    echo
}

if [[ -z "$out" ]]; then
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
            msg "Abgebrochen."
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
fi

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
        err "Keine Ausgabedatei angegeben."
        exit 1
    fi
fi

if [[ -z "$out_given" && -e "$out" ]]; then 
    read -r -p "'$out' existiert bereits. Ueberschreiben? [j/N] " ans
    if [[ ! "$ans" =~ ^[jJyY]$ ]]; then
        msg "Abgebrochen."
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

# ---------- Merge / Umwandlung ----------
rc=0

if (( convert )); then
    analyze_first "${files[0]}"
    build_audio_opts

    # Video-Bitrate fuer den Hardwareencoder (Standard 2M)
    hw_br="2M"
    if [[ "$V_BR" =~ ^[0-9]+$ ]]; then
        hw_br="$(( (V_BR + 500) / 1000 ))k"
    fi

    # Framerate-Option
    fps_opts=()
    [[ -n "$V_FPS" ]] && fps_opts=(-r "$V_FPS")

    crf="$(pick_crf "${V_H:-0}")"

    use_hw=0
    if ffmpeg -hide_banner -encoders 2>/dev/null | grep -q h264_rkmpp; then
        use_hw=1
    fi

    hw_cmd=(ffmpeg "${FF_LOG[@]}" -f concat -safe 0 -i "$list"
            -vf 'format=nv12' "${fps_opts[@]}"
            -c:v h264_rkmpp -b:v "$hw_br"
            "${AUDIO_OPTS[@]}"
            -movflags +faststart
            -y "$out")

    sw_cmd=(ffmpeg "${FF_LOG[@]}" -f concat -safe 0 -i "$list"
            "${fps_opts[@]}"
            -c:v libx264 -preset medium -crf "$crf" -pix_fmt yuv420p
            "${AUDIO_OPTS[@]}"
            -movflags +faststart
            -y "$out")

    msg ""
    msg "Erkannte Parameter der ersten Datei:"
    msg "  Video: ${V_H:+${V_H}p }${V_FPS:+fps=$V_FPS }${V_PIX:+pix=$V_PIX }${V_BR:+bitrate=$((V_BR/1000))k}"
    if (( HAS_AUDIO )); then
        msg "  Audio: ${A_BR:+$((A_BR/1000))k }${A_RATE:+${A_RATE}Hz }${A_CH:+${A_CH}ch}"
    else
        msg "  Audio: keine Tonspur"
    fi

    # ---- nur anzeigen (-p) ----
    if (( show )); then
        echo
        echo "Concat-Liste ($list):"
        sed 's/^/  /' "$list"
        echo
        if (( use_hw )); then
            echo "Hardwareencoding (h264_rkmpp) - wird zuerst versucht:"
            print_cmd "${hw_cmd[@]}"
            echo
            echo "Fallback bei Fehler (libx264):"
        else
            echo "h264_rkmpp nicht verfuegbar, verwendet wird libx264:"
        fi
        print_cmd "${sw_cmd[@]}"
        echo
        echo "(-p: nichts ausgefuehrt, nichts geloescht)"
        exit 0
    fi

    msg ""
    msg "Fuege ${#files[@]} Dateien zusammen und wandle um (H.264, MP4) -> $out"
    msg ""

    done_ok=0
    if (( use_hw )); then
        if "${hw_cmd[@]}"; then
            msg "RKMPP-Hardwareencoding erfolgreich: $out"
            done_ok=1
        else
            err "RKMPP fehlgeschlagen; starte Softwareencoding mit libx264."
            rm -f "$out"
        fi
    fi

    if (( ! done_ok )); then
        "${sw_cmd[@]}"
        rc=$?
        if (( rc != 0 )); then
            err "Softwareencoding fehlgeschlagen (Fehler $rc)."
            exit "$rc"
        fi
    fi
else
    copy_cmd=(ffmpeg "${FF_LOG[@]}" -f concat -safe 0 -i "$list" -c copy -y "$out")

    # ---- nur anzeigen (-p) ----
    if (( show )); then
        echo
        echo "Concat-Liste ($list):"
        sed 's/^/  /' "$list"
        echo
        echo "ffmpeg-Aufruf:"
        print_cmd "${copy_cmd[@]}"
        echo
        echo "(-p: nichts ausgefuehrt, nichts geloescht)"
        exit 0
    fi

    msg ""
    msg "Fuege ${#files[@]} Dateien zusammen -> $out"
    msg ""
    "${copy_cmd[@]}"
    rc=$?
    if (( rc != 0 )); then
        err "ffmpeg ist mit Fehler $rc beendet worden."
        exit "$rc"
    fi
fi

msg ""
msg "Fertig: $out"

# ---------- Originale loeschen (-d) ----------
if (( delete )); then
    if [[ ! -s "$out" ]]; then
        err "Ausgabedatei fehlt oder ist leer - Originale werden NICHT geloescht."
        exit 1
    fi

    out_abs="$(realpath -- "$out")"
    msg ""
    msg "Loesche Originaldateien:"
    for f in "${files[@]}"; do
        f_abs="$(realpath -- "$f")"
        if [[ "$f_abs" == "$out_abs" ]]; then
            msg "  uebersprungen (ist die Ausgabedatei): $f"
            continue
        fi
        if rm -- "$f"; then
            msg "  geloescht: $f"
        else
            err "  FEHLER beim Loeschen: $f"
        fi
    done
fi

exit 0
