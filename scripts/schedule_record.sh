#!/bin/bash

# =========================================================
# schedule_record.sh
#
# ARGS:
#   $1  resolution     e.g. 1920x1080
#   $2  bitrate_mbps   e.g. 5
#   $3  codec          h264 | h265
#   $4  start_epoch    Unix timestamp to start recording
#   $5  duration_sec   How many seconds to record
#   $6  schedule_id    Unique ID string (used for PID/info files)
# =========================================================

RESOLUTION=$1
BITRATE_MBPS=$2
CODEC=$3
START_EPOCH=$4
DURATION_SEC=$5
SCHEDULE_ID=$6

# =========================================================
# VALIDATE ARGS
# =========================================================

if [ -z "$RESOLUTION" ] || [ -z "$BITRATE_MBPS" ] || [ -z "$CODEC" ] || \
   [ -z "$START_EPOCH" ] || [ -z "$DURATION_SEC" ] || [ -z "$SCHEDULE_ID" ]; then
    echo "ERROR: Missing arguments."
    echo "Usage: $0 <resolution> <bitrate_mbps> <codec> <start_epoch> <duration_sec> <schedule_id>"
    exit 1
fi

# =========================================================
# PATHS
# =========================================================

SCHED_DIR="/tmp/cctv_schedules"
mkdir -p "$SCHED_DIR"

PID_FILE="$SCHED_DIR/sched_${SCHEDULE_ID}.pid"
GST_PID_FILE="$SCHED_DIR/sched_${SCHEDULE_ID}_gst.pid"
INFO_FILE="$SCHED_DIR/sched_${SCHEDULE_ID}.info"

RECORD_DIR="/opt/cctv/recordings"
mkdir -p "$RECORD_DIR"

# =========================================================
# WRITE OWN PID SO API CAN CANCEL US
# =========================================================

echo $$ > "$PID_FILE"

# =========================================================
# RESOLUTION PARSE
# =========================================================

WIDTH=$(echo "$RESOLUTION"  | cut -d'x' -f1)
HEIGHT=$(echo "$RESOLUTION" | cut -d'x' -f2)

# CONVERT Mbps TO bps
BITRATE=$((BITRATE_MBPS * 1000000))

# =========================================================
# SELECT ENCODER / PARSER / MUXER
# H.265: omxh265enc drops PTS → must use matroskamux (.mkv)
#        and must NOT pass use-dmabuf=true
# H.264: mp4mux works fine, use-dmabuf=true is safe
# =========================================================

if [ "$CODEC" = "h265" ]; then
    ENCODER="omxh265enc"
    PARSER="h265parse"
    MUXER="matroskamux"
    EXT="mkv"
    DMABUF_OPT=""
else
    ENCODER="omxh264enc"
    PARSER="h264parse"
    MUXER="mp4mux"
    EXT="mp4"
    DMABUF_OPT="use-dmabuf=true"
fi

# =========================================================
# OUTPUT FILE
# =========================================================

TIMESTAMP=$(date -d "@${START_EPOCH}" +"%Y-%m-%d_%H-%M-%S" 2>/dev/null \
            || date -r "${START_EPOCH}" +"%Y-%m-%d_%H-%M-%S")

OUTPUT_FILE="$RECORD_DIR/sched_${CODEC}_${RESOLUTION}_${TIMESTAMP}.${EXT}"

# =========================================================
# WRITE INFO FILE  (key=value, read by API /api/schedule/list)
# =========================================================

write_info() {
    cat > "$INFO_FILE" << EOF
schedule_id=$SCHEDULE_ID
status=$1
resolution=$RESOLUTION
bitrate=$BITRATE_MBPS
codec=$CODEC
start_epoch=$START_EPOCH
duration_sec=$DURATION_SEC
output_file=$OUTPUT_FILE
message=$2
EOF
}

write_info "waiting" "Waiting for start time"

echo "======================================="
echo " SCHEDULED RECORDING"
echo "======================================="
echo "Schedule ID : $SCHEDULE_ID"
echo "Resolution  : $RESOLUTION  (${WIDTH}x${HEIGHT})"
echo "Bitrate     : ${BITRATE_MBPS} Mbps  (${BITRATE} bps)"
echo "Codec       : $CODEC  ->  $ENCODER"
echo "Start Epoch : $START_EPOCH"
echo "Duration    : ${DURATION_SEC}s"
echo "Output      : $OUTPUT_FILE"
echo "======================================="

# =========================================================
# WAIT UNTIL START TIME
# =========================================================

NOW=$(date +%s)
WAIT_SEC=$((START_EPOCH - NOW))

if [ "$WAIT_SEC" -le 0 ]; then
    echo "ERROR: start_epoch is in the past."
    write_info "error" "Start time was in the past"
    rm -f "$PID_FILE"
    exit 1
fi

echo ""
echo "Waiting ${WAIT_SEC} seconds until scheduled start..."
sleep "$WAIT_SEC"

# Check we weren't cancelled while sleeping
if [ ! -f "$PID_FILE" ]; then
    echo "Schedule was cancelled while waiting. Exiting."
    exit 0
fi

# =========================================================
# CONFIGURE MIPI CAMERA PIPELINE
# =========================================================

echo ""
echo "[1/3] Configuring MIPI camera pipeline..."

media-ctl -l '"os05b10 0-0036":0 -> "csi-16000400.csi2":0 [1]'
media-ctl -l '"csi-16000400.csi2":1 -> "cru-ip-16000000.video":0 [1]'
media-ctl -l '"cru-ip-16000000.video":1 -> "CRU output":0 [1]'

media-ctl -d /dev/media0 \
    --set-v4l2 '"os05b10 0-0036":0 [fmt:SBGGR10_1X10/'"${WIDTH}x${HEIGHT}"']'

media-ctl -d /dev/media0 \
    --set-v4l2 '"csi-16000400.csi2":1 [fmt:SBGGR10_1X10/'"${WIDTH}x${HEIGHT}"']'

media-ctl -d /dev/media0 \
    --set-v4l2 '"cru-ip-16000000.video":1 [fmt:SBGGR10_1X10/'"${WIDTH}x${HEIGHT}"']'

echo "Media pipeline configured."

# =========================================================
# START GSTREAMER RECORDING
# =========================================================

echo ""
echo "[2/3] Starting GStreamer recording pipeline..."

write_info "recording" "Recording in progress"

gst-launch-1.0 -e \
v4l2src device=/dev/video0 io-mode=dmabuf ! \
video/x-bayer,format=bggr,width=$WIDTH,height=$HEIGHT ! \
emmetraisp ! \
video/x-raw,format=NV12,width=$WIDTH,height=$HEIGHT ! \
$ENCODER control-rate=2 target-bitrate=$BITRATE $DMABUF_OPT ! \
$PARSER config-interval=1 ! \
$MUXER ! \
filesink location=$OUTPUT_FILE \
> "$SCHED_DIR/sched_${SCHEDULE_ID}_gst.log" 2>&1 &

GST_PID=$!
echo "$GST_PID" > "$GST_PID_FILE"

echo "GStreamer PID: $GST_PID"
echo "Recording to: $OUTPUT_FILE"

# =========================================================
# WAIT FOR DURATION
# =========================================================

echo ""
echo "[3/3] Recording for ${DURATION_SEC} seconds..."
sleep "$DURATION_SEC"

# =========================================================
# STOP GSTREAMER CLEANLY  (SIGINT → wait → SIGKILL fallback)
# =========================================================

echo ""
echo "Duration reached. Stopping GStreamer..."

if [ -f "$GST_PID_FILE" ]; then
    GST_PID=$(cat "$GST_PID_FILE")

    # SIGINT first — allows GStreamer to flush EOS and close file properly
    kill -2 "$GST_PID" 2>/dev/null
    sleep 3

    # SIGKILL fallback if still running
    if kill -0 "$GST_PID" 2>/dev/null; then
        echo "GStreamer still running after SIGINT — sending SIGKILL..."
        kill -9 "$GST_PID" 2>/dev/null
    fi

    rm -f "$GST_PID_FILE"
fi

# =========================================================
# DONE
# =========================================================

write_info "done" "Recording completed: $OUTPUT_FILE"

rm -f "$PID_FILE"

echo ""
echo "======================================="
echo " SCHEDULED RECORDING COMPLETE"
echo "======================================="
echo "Output : $OUTPUT_FILE"
ls -lh "$OUTPUT_FILE" 2>/dev/null || echo "WARNING: output file not found"
echo "======================================="