#!/bin/bash

echo ""
echo "Configuring MIPI Camera..."

media-ctl -l '"os05b10 0-0036":0 -> "csi-16000400.csi2":0 [1]'
media-ctl -l '"csi-16000400.csi2":1 -> "cru-ip-16000000.video":0 [1]'
media-ctl -l '"cru-ip-16000000.video":1 -> "CRU output":0 [1]'

media-ctl -d /dev/media0 --set-v4l2 '"os05b10 0-0036":0 [fmt:SBGGR10_1X10/1920x1080]'
media-ctl -d /dev/media0 --set-v4l2 '"csi-16000400.csi2":1 [fmt:SBGGR10_1X10/1920x1080]'
media-ctl -d /dev/media0 --set-v4l2 '"cru-ip-16000000.video":1 [fmt:SBGGR10_1X10/1920x1080]'

sleep 1

echo "Setup done"