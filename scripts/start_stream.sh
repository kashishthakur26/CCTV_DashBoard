#!/bin/bash

echo "======================================="
echo " CCTV Streaming Startup"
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
# SELECT ENCODER / PARSER
# H.265: omxh265enc does NOT support use-dmabuf (drops PTS)
# H.264: use-dmabuf=true works fine
# =========================================================

if [ "$CODEC" = "h265" ]; then
    ENCODER="omxh265enc"
    PARSER="h265parse"
    DMABUF_OPT=""
else
    ENCODER="omxh264enc"
    PARSER="h264parse"
    DMABUF_OPT="use-dmabuf=true"
fi

echo ""
echo "Resolution : $RESOLUTION  (${WIDTH}x${HEIGHT})"
echo "Bitrate    : ${BITRATE_MBPS} Mbps  (${BITRATE} bps)"
echo "Codec      : $CODEC  ->  $ENCODER"
echo ""

# =========================================================
# [1] STOP OLD GSTREAMER
# =========================================================

echo "[1] Stopping old GStreamer pipelines..."

GST_PID=$(ps | grep gst-launch-1.0 | grep -v grep | awk '{print $1}')

if [ ! -z "$GST_PID" ]; then
    echo "Killing GStreamer PID: $GST_PID"
    kill -9 $GST_PID
else
    echo "No GStreamer process found"
fi

sleep 2

# =========================================================
# [2] STOP OLD MEDIAMTX
# =========================================================

echo ""
echo "[2] Stopping old MediaMTX process..."

MEDIA_PID=$(ps | grep mediamtx | grep -v grep | awk '{print $1}')

if [ ! -z "$MEDIA_PID" ]; then
    echo "Killing MediaMTX PID: $MEDIA_PID"
    kill -9 $MEDIA_PID
else
    echo "No MediaMTX process found"
fi

sleep 2

# =========================================================
# [3] CONFIGURE MIPI CAMERA
# =========================================================

echo ""
echo "[3] Configuring MIPI Camera..."

media-ctl -l '"os05b10 0-0036":0 -> "csi-16000400.csi2":0 [1]'
media-ctl -l '"csi-16000400.csi2":1 -> "cru-ip-16000000.video":0 [1]'
media-ctl -l '"cru-ip-16000000.video":1 -> "CRU output":0 [1]'

media-ctl -d /dev/media0 --set-v4l2 '"os05b10 0-0036":0 [fmt:SBGGR10_1X10/'"${WIDTH}x${HEIGHT}"']'
media-ctl -d /dev/media0 --set-v4l2 '"csi-16000400.csi2":1 [fmt:SBGGR10_1X10/'"${WIDTH}x${HEIGHT}"']'
media-ctl -d /dev/media0 --set-v4l2 '"cru-ip-16000000.video":1 [fmt:SBGGR10_1X10/'"${WIDTH}x${HEIGHT}"']'

sleep 2

# =========================================================
# [4] START MEDIAMTX
# =========================================================

echo ""
echo "[4] Starting MediaMTX..."

cd /opt/cctv/scripts || exit

./mediamtx mediamtx.yml > /tmp/mediamtx.log 2>&1 &

sleep 3

# =========================================================
# [5] START GSTREAMER PIPELINE
# =========================================================

echo ""
echo "[5] Starting GStreamer Pipeline..."

gst-launch-1.0 -e \
v4l2src device=/dev/video0 io-mode=dmabuf ! \
video/x-bayer,format=bggr,width=$WIDTH,height=$HEIGHT,framerate=60/1 ! \
emmetraisp ! \
video/x-raw,format=NV12,width=$WIDTH,height=$HEIGHT ! \
$ENCODER control-rate=2 target-bitrate=$BITRATE $DMABUF_OPT ! \
$PARSER config-interval=1 ! \
mpegtsmux ! \
udpsink host=127.0.0.1 port=5000 sync=false \
> /tmp/gst_stream.log 2>&1 &

sleep 3

echo ""
echo "======================================="
echo " Streaming Started Successfully"
echo "======================================="
echo "Stream URL : http://$(hostname -I | awk '{print $1}'):8888/mystream/"
echo "======================================="
wait
