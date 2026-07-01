#!/bin/bash

echo "======================================="
echo " STOP STREAM + RECORD"
echo "======================================="

if [ -f /tmp/stream_record.pid ]; then

    PID=$(cat /tmp/stream_record.pid)

    echo "Stopping PID: $PID"

    kill -2 $PID

    rm -f /tmp/stream_record.pid

else

    echo "No stream_record PID file found"

fi