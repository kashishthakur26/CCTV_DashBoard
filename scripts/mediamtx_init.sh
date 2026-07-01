#!/bin/bash

echo ""
echo "[4] Starting MediaMTX..."

cd /opt/cctv/scripts || exit

./mediamtx mediamtx.yml > /tmp/mediamtx.log 2>&1 &

sleep 2

echo "Done initiation of MediaMTX..."