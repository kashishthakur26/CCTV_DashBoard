#!/bin/bash

echo "======================================="
echo "      CCTV RECORDING STARTED"
echo "======================================="

# =========================================================
# INPUT ARGUMENTS
# =========================================================

RESOLUTION=${1:-"1920x1080"}
BITRATE_MBPS=${2:-5}
CODEC=${3:-"h264"}

# =========================================================
# RESOLUTION PARSE
# =========================================================

WIDTH=$(echo $RESOLUTION | cut -d'x' -f1)
HEIGHT=$(echo $RESOLUTION | cut -d'x' -f2)

# CONVERT Mbps TO bps
BITRATE=$((BITRATE_MBPS * 1000000))

# =========================================================
# SELECT ENCODER / PARSER / MUXER
# H.265: omxh265enc drops PTS → mp4mux fails → use matroskamux (.mkv)
#        also must NOT use use-dmabuf=true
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

echo ""
echo "Resolution : $RESOLUTION  (${WIDTH}x${HEIGHT})"
echo "Bitrate    : ${BITRATE_MBPS} Mbps  (${BITRATE} bps)"
echo "Codec      : $CODEC  ->  $ENCODER"
echo ""

# ---------------------------------------------------
# Stop old recording if already running
# ---------------------------------------------------

if [ -f /tmp/cctv_record.pid ]; then

    OLD_PID=$(cat /tmp/cctv_record.pid)

    echo "Old recording process found."
    echo "Stopping PID: $OLD_PID"

    kill -9 $OLD_PID 2>/dev/null

    rm -f /tmp/cctv_record.pid

    sleep 2
fi

# ---------------------------------------------------
# Recording Directory
# ---------------------------------------------------

BASE_DIR="/opt/cctv/recordings"

mkdir -p $BASE_DIR

# ---------------------------------------------------
# Generate Timestamp Filename
# ---------------------------------------------------

TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")

OUTPUT_FILE="${BASE_DIR}/cam_${CODEC}_${RESOLUTION}_${TIMESTAMP}.$EXT"

echo "Recording will be saved as:"
echo "$OUTPUT_FILE"

# ---------------------------------------------------
# [1] Configure Media Pipeline
# ---------------------------------------------------

echo ""
echo "[1/4] Configuring media pipeline..."

media-ctl -l '"os05b10 0-0036":0 -> "csi-16000400.csi2":0 [1]'
media-ctl -l '"csi-16000400.csi2":1 -> "cru-ip-16000000.video":0 [1]'
media-ctl -l '"cru-ip-16000000.video":1 -> "CRU output":0 [1]'

media-ctl -d /dev/media0 \
--set-v4l2 '"os05b10 0-0036":0 [fmt:SBGGR10_1X10/'"${WIDTH}x${HEIGHT}"']'

media-ctl -d /dev/media0 \
--set-v4l2 '"csi-16000400.csi2":1 [fmt:SBGGR10_1X10/'"${WIDTH}x${HEIGHT}"']'

media-ctl -d /dev/media0 \
--set-v4l2 '"cru-ip-16000000.video":1 [fmt:SBGGR10_1X10/'"${WIDTH}x${HEIGHT}"']'

echo "Media pipeline configured successfully."

# ---------------------------------------------------
# [2] Detect Camera
# ---------------------------------------------------

echo ""
echo "[2/4] Detecting camera..."

CAMERA=$(/usr/share/06_gst-videorecord/detect_camera.sh)

if [ -z "$CAMERA" ]; then
    echo "ERROR: Camera not detected!"
    exit 1
fi

echo "Detected camera: $CAMERA"

# ---------------------------------------------------
# [3] Prepare Recording Directory
# ---------------------------------------------------

echo ""
echo "[3/4] Preparing recording directory..."

cd $BASE_DIR

# ---------------------------------------------------
# [4] Start GStreamer Recording Pipeline
# ---------------------------------------------------

echo ""
echo "[4/4] Starting recording pipeline..."

gst-launch-1.0 -e \
v4l2src device=$CAMERA io-mode=dmabuf ! \
video/x-bayer,format=bggr,width=$WIDTH,height=$HEIGHT ! \
emmetraisp ! \
video/x-raw,format=NV12,width=$WIDTH,height=$HEIGHT ! \
$ENCODER control-rate=2 target-bitrate=$BITRATE $DMABUF_OPT ! \
$PARSER config-interval=1 ! \
$MUXER ! \
filesink location=$OUTPUT_FILE \
> "${BASE_DIR}/recording.log" 2>&1 &

RECORD_PID=$!

echo $RECORD_PID > /tmp/cctv_record.pid

echo ""
echo "======================================="
echo " Recording Started Successfully"
echo "======================================="
echo "Recording PID  : $RECORD_PID"
echo "Output File    : $OUTPUT_FILE"
echo "======================================="
