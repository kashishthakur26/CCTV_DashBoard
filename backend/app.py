from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
import subprocess
import psutil
import os
import glob
from pydantic import BaseModel

app = FastAPI()

# =========================================================
# MODELS
# =========================================================

class StreamConfig(BaseModel):
    resolution : str
    bitrate    : int          # integer Mbps — frontend must send int, not string
    codec      : str

class ScheduleConfig(BaseModel):
    resolution   : str
    bitrate      : int        # integer Mbps
    codec        : str
    start_epoch  : int
    duration_sec : int
    schedule_id  : str

# =========================================================
# CORS
# =========================================================

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# =========================================================
# SCRIPT PATHS
# =========================================================

SCRIPTS_DIR = "/opt/cctv/scripts"

SETUP_SCRIPT              = f"{SCRIPTS_DIR}/setup.sh"
MEDIAMTX_START_SCRIPT     = f"{SCRIPTS_DIR}/mediamtx_init.sh"
MEDIAMTX_STOP_SCRIPT      = f"{SCRIPTS_DIR}/stop_mediamtx.sh"
STREAM_SCRIPT             = f"{SCRIPTS_DIR}/start_stream.sh"
STOP_STREAM_SCRIPT        = f"{SCRIPTS_DIR}/stop_stream.sh"
RECORD_SCRIPT             = f"{SCRIPTS_DIR}/start_recording.sh"
STOP_RECORD_SCRIPT        = f"{SCRIPTS_DIR}/stop_recording.sh"
STREAM_RECORD_SCRIPT      = f"{SCRIPTS_DIR}/stream_record.sh"
STOP_STREAM_RECORD_SCRIPT = f"{SCRIPTS_DIR}/stop_stream_record.sh"
SCHEDULE_SCRIPT           = f"{SCRIPTS_DIR}/schedule_record.sh"

SCHED_DIR = "/tmp/cctv_schedules"

# =========================================================
# ROOT
# =========================================================

@app.get("/")
def root():
    return {"status": "CCTV Backend Running"}

# =========================================================
# CAMERA SETUP
# =========================================================

@app.post("/api/setup/start")
def setup_camera():
    subprocess.Popen(["bash", SETUP_SCRIPT])
    return {"status": "camera setup started"}

# =========================================================
# MEDIAMTX
# =========================================================

@app.post("/api/mediamtx/start")
def start_mediamtx():
    subprocess.Popen(["bash", MEDIAMTX_START_SCRIPT])
    return {"status": "mediamtx started"}

@app.post("/api/mediamtx/stop")
def stop_mediamtx():
    subprocess.call(["bash", MEDIAMTX_STOP_SCRIPT])
    return {"status": "mediamtx stopped"}

# =========================================================
# STREAMING
# =========================================================

@app.post("/api/stream/start")
def start_stream(config: StreamConfig):
    print(f"[STREAM START] resolution={config.resolution} bitrate={config.bitrate} codec={config.codec}")
    subprocess.Popen([
        "bash", STREAM_SCRIPT,
        config.resolution,
        str(config.bitrate),
        config.codec
    ])
    return {"status": "stream started"}

@app.post("/api/stream/stop")
def stop_stream():
    subprocess.call(["bash", STOP_STREAM_SCRIPT])
    return {"status": "stream stopped"}

# =========================================================
# RECORDING
# =========================================================

@app.post("/api/record/start")
def start_record(config: StreamConfig):
    print(f"[RECORD START] resolution={config.resolution} bitrate={config.bitrate} codec={config.codec}")
    subprocess.Popen([
        "bash", RECORD_SCRIPT,
        config.resolution,
        str(config.bitrate),
        config.codec
    ])
    return {"status": "recording started"}

@app.post("/api/record/stop")
def stop_record():
    subprocess.call(["bash", STOP_RECORD_SCRIPT])
    return {"status": "recording stopped"}

# =========================================================
# STREAM + RECORD
# =========================================================

@app.post("/api/streamrecord/start")
def start_stream_record(config: StreamConfig):
    print(f"[STREAM+REC START] resolution={config.resolution} bitrate={config.bitrate} codec={config.codec}")
    subprocess.Popen([
        "bash", STREAM_RECORD_SCRIPT,
        config.resolution,
        str(config.bitrate),
        config.codec
    ])
    return {"status": "stream + record started"}

@app.post("/api/streamrecord/stop")
def stop_stream_record():
    subprocess.call(["bash", STOP_STREAM_RECORD_SCRIPT])
    return {"status": "stream + record stopped"}

# =========================================================
# SCHEDULED RECORDING
# =========================================================

@app.post("/api/schedule/add")
def schedule_add(config: ScheduleConfig):
    print(f"[SCHEDULE ADD] id={config.schedule_id} start={config.start_epoch} dur={config.duration_sec}")
    subprocess.Popen([
        "bash", SCHEDULE_SCRIPT,
        config.resolution,
        str(config.bitrate),
        config.codec,
        str(config.start_epoch),
        str(config.duration_sec),
        config.schedule_id
    ])
    return {"status": "schedule queued", "schedule_id": config.schedule_id}

@app.post("/api/schedule/cancel/{schedule_id}")
def schedule_cancel(schedule_id: str):
    pid_file = f"{SCHED_DIR}/sched_{schedule_id}.pid"
    gst_pid_file = f"{SCHED_DIR}/sched_{schedule_id}_gst.pid"
    info_file = f"{SCHED_DIR}/sched_{schedule_id}.info"

    cancelled = False

    for pf in [pid_file, gst_pid_file]:
        if os.path.exists(pf):
            try:
                with open(pf) as f:
                    pid = int(f.read().strip())
                os.kill(pid, 9)
                os.remove(pf)
                cancelled = True
            except Exception as e:
                print(f"Cancel PID error: {e}")

    # Write cancelled status to info file
    if os.path.exists(info_file):
        try:
            with open(info_file, "a") as f:
                f.write("\nstatus=cancelled\n")
        except Exception:
            pass

    return {"status": "cancelled" if cancelled else "not_found", "schedule_id": schedule_id}

@app.get("/api/schedule/status/{schedule_id}")
def schedule_status(schedule_id: str):
    info_file = f"{SCHED_DIR}/sched_{schedule_id}.info"
    if not os.path.exists(info_file):
        return {"status": "unknown", "schedule_id": schedule_id}

    data = {}
    try:
        with open(info_file) as f:
            for line in f:
                line = line.strip()
                if "=" in line:
                    k, v = line.split("=", 1)
                    data[k.strip()] = v.strip()
    except Exception as e:
        return {"status": "error", "message": str(e)}

    return data

@app.get("/api/schedule/list")
def schedule_list():
    os.makedirs(SCHED_DIR, exist_ok=True)
    results = []
    for info_file in glob.glob(f"{SCHED_DIR}/sched_*.info"):
        data = {}
        try:
            with open(info_file) as f:
                for line in f:
                    line = line.strip()
                    if "=" in line:
                        k, v = line.split("=", 1)
                        data[k.strip()] = v.strip()
            results.append(data)
        except Exception:
            pass
    return results

# =========================================================
# STATUS
# =========================================================

@app.get("/api/status")
def status():
    gst_running = any(
        "gst-launch-1.0" in (p.name() or "")
        for p in psutil.process_iter()
    )

    mediamtx_running = any(
        "mediamtx" in (p.name() or "")
        for p in psutil.process_iter()
    )

    record_running       = os.path.exists("/tmp/cctv_record.pid")
    stream_record_running = os.path.exists("/tmp/stream_record.pid")

    # Count active schedules
    os.makedirs(SCHED_DIR, exist_ok=True)
    active_schedules = 0
    for pf in glob.glob(f"{SCHED_DIR}/sched_*.pid"):
        # exclude gst pid files
        if "_gst.pid" not in pf:
            active_schedules += 1

    return {
        "camera_setup"    : os.path.exists(SETUP_SCRIPT),
        "mediamtx"        : mediamtx_running,
        "streaming"       : gst_running,
        "recording"       : record_running,
        "stream_record"   : stream_record_running,
        "active_schedules": active_schedules,
    }
