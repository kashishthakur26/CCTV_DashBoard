#!/bin/bash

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