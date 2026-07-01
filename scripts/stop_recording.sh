#!/bin/bash

echo "======================================="
echo "      STOPPING RECORDING"
echo "======================================="

# ---------------------------------------------------
# Check PID File
# ---------------------------------------------------

if [ ! -f /tmp/cctv_record.pid ]; then

    echo ""
    echo "No active recording found."
    exit 1

fi

# ---------------------------------------------------
# Read PID
# ---------------------------------------------------

PID=$(cat /tmp/cctv_record.pid)

echo ""
echo "Recording PID: $PID"

# ---------------------------------------------------
# Kill Recording Process
# ---------------------------------------------------

kill -9 $PID 2>/dev/null

if [ $? -eq 0 ]; then

    echo ""
    echo "Recording stopped successfully."

else

    echo ""
    echo "Failed to stop recording process."

fi

# ---------------------------------------------------
# Cleanup
# ---------------------------------------------------

rm -f /tmp/cctv_record.pid

echo ""
echo "Cleanup completed."

echo ""
echo "======================================="
echo "       RECORDING STOPPED"
echo "======================================="
