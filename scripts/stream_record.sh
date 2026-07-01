#!/bin/bash

echo "======================================="
echo " STREAM + RECORD STARTED"
echo "======================================="

# =========================================================
# INPUT ARGUMENTS
# =========================================================

RESOLUTION=$1
BITRATE_MBPS=$2
CODEC=$3

# =========================================================
# RESOLUTION PARSE
# =========================================================

WIDTH=$(echo $RESOLUTION | cut -d'x' -f1)
HEIGHT=$(echo $RESOLUTION | cut -d'x' -f2)

# CONVERT Mbps TO bps
BITRATE=$((BITRATE_MBPS * 1000000))

# =========================================================
# DEBUG INFO
# =========================================================

echo ""
echo "Resolution : $RESOLUTION"
echo "Width      : $WIDTH"
echo "Height     : $HEIGHT"
echo "Bitrate    : $BITRATE"
echo "Codec      : $CODEC"
echo ""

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

echo "Encoder : $ENCODER"
echo "Parser  : $PARSER"

# =========================================================
# RECORDING PATH
# =========================================================

RECORD_DIR="/opt/cctv/recordings"

mkdir -p $RECORD_DIR

TIMESTAMP=$(date +"%Y%m%d_%H%M%S")

OUTPUT_FILE="$RECORD_DIR/output_$TIMESTAMP.$EXT"

echo ""
echo "Recording File:"
echo "$OUTPUT_FILE"
echo ""

# =========================================================
# STOP OLD GSTREAMER
# =========================================================

pkill -f "gst-launch-1.0"

sleep 2

# =========================================================
# START GSTREAMER PIPELINE
# =========================================================

gst-launch-1.0 -e \
v4l2src device=/dev/video0 io-mode=dmabuf ! \
video/x-bayer,format=bggr,width=$WIDTH,height=$HEIGHT ! \
emmetraisp ! \
video/x-raw,format=NV12,width=$WIDTH,height=$HEIGHT ! \
$ENCODER control-rate=2 target-bitrate=$BITRATE $DMABUF_OPT ! \
$PARSER config-interval=1 ! \
tee name=t \
\
t. ! queue ! \
mpegtsmux ! \
udpsink host=127.0.0.1 port=5000 sync=false \
\
t. ! queue ! \
$MUXER ! \
filesink location=$OUTPUT_FILE \
> /tmp/stream_record.log 2>&1 &

GST_PID=$!

# =========================================================
# SAVE PID
# =========================================================

echo $GST_PID > /tmp/stream_record.pid

echo ""
echo "======================================="
echo " PIPELINE RUNNING"
echo "======================================="
echo "PID: $GST_PID"
echo ""

wait
