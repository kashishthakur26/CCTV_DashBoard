#!/bin/bash

echo "======================================="
echo " Stopping Streaming"
echo "======================================="

echo ""
echo "[1] Stopping GStreamer..."

GST_PID=$(ps | grep gst-launch-1.0 | grep -v grep | awk '{print $1}')

if [ ! -z "$GST_PID" ]; then
    echo "Killing GStreamer PID: $GST_PID"
    kill -9 $GST_PID
else
    echo "No GStreamer process found"
fi

sleep 2

echo ""
echo "======================================="
echo " Streaming Stopped"
echo "======================================="
