// ============================================================
//  CCTV Control Dashboard — app.js
// ============================================================

const API = "";          // same-origin; change to "http://<ip>:8000" if needed
const STREAM_HLS_URL = `http://${location.hostname}:8888/mystream/`;

// ============================================================
//  CLOCK
// ============================================================

function updateClock() {
    const now  = new Date();
    const pad  = n => String(n).padStart(2, "0");
    document.getElementById("clock").textContent =
        `${pad(now.getHours())}:${pad(now.getMinutes())}:${pad(now.getSeconds())}`;
}
setInterval(updateClock, 1000);
updateClock();

// ============================================================
//  TOAST
// ============================================================

function toast(msg, type = "info") {
    const el = document.getElementById("toast");
    el.textContent  = msg;
    el.className    = `toast show ${type}`;
    clearTimeout(el._t);
    el._t = setTimeout(() => el.classList.remove("show"), 3500);
}

// ============================================================
//  PIPELINE CONFIG  — always returns {resolution, bitrate, codec}
//  bitrate is sent as an integer (fixes 422 Unprocessable Entity)
// ============================================================

function getConfig() {
    return {
        resolution : document.getElementById("resolution").value,
        bitrate    : parseInt(document.getElementById("bitrate").value, 10),
        codec      : document.getElementById("h264Btn").classList.contains("active")
                     ? "h264" : "h265"
    };
}

// ============================================================
//  BITRATE SYNC
// ============================================================

function syncBitrate(val) {
    document.getElementById("bitrate").value = val;
}

function syncBitrateFromNum(val) {
    const clamped = Math.min(20, Math.max(1, parseInt(val, 10) || 1));
    document.getElementById("bitrateSlider").value = clamped;
    document.getElementById("bitrate").value        = clamped;
}

// ============================================================
//  CODEC TOGGLE
// ============================================================

function selectCodec(codec) {
    document.getElementById("h264Btn").classList.toggle("active", codec === "h264");
    document.getElementById("h265Btn").classList.toggle("active", codec === "h265");
}

// ============================================================
//  GENERIC API HELPERS
// ============================================================

async function apiPost(path, body = null) {
    try {
        const opts = {
            method  : "POST",
            headers : { "Content-Type": "application/json" }
        };
        if (body) opts.body = JSON.stringify(body);

        const r = await fetch(API + path, opts);
        const j = await r.json();

        if (!r.ok) {
            console.error("API error", r.status, j);
            toast(`Error ${r.status}: ${JSON.stringify(j.detail ?? j)}`, "error");
            return null;
        }
        return j;
    } catch (e) {
        toast("Network error — backend offline?", "error");
        console.error(e);
        return null;
    }
}

async function apiGet(path) {
    try {
        const r = await fetch(API + path);
        return r.ok ? r.json() : null;
    } catch {
        return null;
    }
}

// ============================================================
//  CAMERA SETUP
// ============================================================

async function cameraSetup() {
    const j = await apiPost("/api/setup/start");
    if (j) toast("Camera setup started", "ok");
}

// ============================================================
//  MEDIAMTX
// ============================================================

async function startMediaMTX() {
    const j = await apiPost("/api/mediamtx/start");
    if (j) toast("MediaMTX started", "ok");
}

async function stopMediaMTX() {
    const j = await apiPost("/api/mediamtx/stop");
    if (j) toast("MediaMTX stopped", "warn");
}

// ============================================================
//  STREAM
// ============================================================

async function startStream() {
    const cfg = getConfig();
    console.log("startStream payload:", cfg);
    const j = await apiPost("/api/stream/start", cfg);
    if (j) toast("Stream started", "ok");
}

async function stopStream() {
    const j = await apiPost("/api/stream/stop");
    if (j) toast("Stream stopped", "warn");
}

// ============================================================
//  RECORD
// ============================================================

async function startRecord() {
    const cfg = getConfig();
    console.log("startRecord payload:", cfg);
    const j = await apiPost("/api/record/start", cfg);
    if (j) toast("Recording started", "ok");
}

async function stopRecord() {
    const j = await apiPost("/api/record/stop");
    if (j) toast("Recording stopped", "warn");
}

// ============================================================
//  STREAM + RECORD
// ============================================================

async function startStreamRecord() {
    const cfg = getConfig();
    console.log("startStreamRecord payload:", cfg);
    const j = await apiPost("/api/streamrecord/start", cfg);
    if (j) toast("Stream + Record started", "ok");
}

async function stopStreamRecord() {
    const j = await apiPost("/api/streamrecord/stop");
    if (j) toast("Stream + Record stopped", "warn");
}

// ============================================================
//  STATUS POLLING
// ============================================================

const STATUS_LABELS = {
    camera_setup  : "Camera Setup",
    mediamtx      : "MediaMTX",
    streaming     : "Streaming",
    recording     : "Recording",
    stream_record : "Strm+Rec",
    schedules     : "Schedules"
};

async function fetchStatus() {
    const s = await apiGet("/api/status");
    const grid = document.getElementById("statusGrid");
    const pill = document.getElementById("systemStatus");

    if (!s) {
        grid.innerHTML = `<div class="status-item offline">
            <div class="status-item-label">Backend</div>
            <div class="status-item-val stopped">■ OFFLINE</div>
        </div>`;
        pill.textContent  = "● BACKEND OFFLINE";
        pill.className    = "status-pill offline";
        return;
    }

    pill.textContent = "● SYSTEM ONLINE";
    pill.className   = "status-pill";

    // Count active schedules
    const activeSched = schedules.filter(sc => sc.status === "waiting" || sc.status === "recording").length;

    const merged = { ...s, schedules: activeSched > 0 ? activeSched : false };

    grid.innerHTML = Object.entries(STATUS_LABELS).map(([key, label]) => {
        const val = merged[key];
        let display, cls;

        if (key === "schedules") {
            if (!val) { display = "NONE"; cls = "stopped"; }
            else       { display = `${val} active`; cls = "running"; }
        } else {
            display = val ? "▶ RUNNING" : "■ STOPPED";
            cls     = val ? "running"   : "stopped";
        }

        return `<div class="status-item">
            <div class="status-item-label">${label}</div>
            <div class="status-item-val ${cls}">${display}</div>
        </div>`;
    }).join("");
}

setInterval(fetchStatus, 3000);
fetchStatus();

// ============================================================
//  SCHEDULED RECORDING
// ============================================================

let schedules   = [];
let schedIdNext = 1;

// Seed datetime-local with "now + 5 min"
(function seedDateTime() {
    const d   = new Date(Date.now() + 5 * 60 * 1000);
    const pad = n => String(n).padStart(2, "0");
    const iso = `${d.getFullYear()}-${pad(d.getMonth()+1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
    document.getElementById("schedDateTime").value = iso;
})();

async function addSchedule() {
    const dtVal = document.getElementById("schedDateTime").value;
    if (!dtVal) { toast("Pick a start date & time", "error"); return; }

    const startEpoch = Math.floor(new Date(dtVal).getTime() / 1000);
    if (startEpoch <= Math.floor(Date.now() / 1000)) {
        toast("Start time must be in the future", "error");
        return;
    }

    const h   = parseInt(document.getElementById("schedHours").value,   10) || 0;
    const m   = parseInt(document.getElementById("schedMinutes").value,  10) || 0;
    const sec = parseInt(document.getElementById("schedSeconds").value,  10) || 0;
    const dur = h * 3600 + m * 60 + sec;

    if (dur <= 0) { toast("Duration must be > 0", "error"); return; }

    const cfg = getConfig();
    const id  = `sched_${schedIdNext++}`;

    const payload = {
        resolution   : cfg.resolution,
        bitrate      : cfg.bitrate,          // integer
        codec        : cfg.codec,
        start_epoch  : startEpoch,
        duration_sec : dur,
        schedule_id  : id
    };

    console.log("addSchedule payload:", payload);

    const j = await apiPost("/api/schedule/add", payload);
    if (!j) return;

    schedules.push({
        id       : id,
        startEpoch,
        dur,
        config   : cfg,
        status   : "waiting",
        startStr : new Date(startEpoch * 1000).toLocaleString()
    });

    renderSchedules();
    toast(`Scheduled: ${id}`, "ok");
}

async function cancelSchedule(id) {
    const j = await apiPost(`/api/schedule/cancel/${id}`);
    if (j) {
        schedules = schedules.map(s => s.id === id ? { ...s, status: "cancelled" } : s);
        renderSchedules();
        toast(`Cancelled: ${id}`, "warn");
    }
}

function clearDoneSchedules() {
    schedules = schedules.filter(s => s.status === "waiting" || s.status === "recording");
    renderSchedules();
}

function renderSchedules() {
    const list  = document.getElementById("schedList");
    const badge = document.getElementById("schedBadge");
    const count = document.getElementById("schedBadgeCount");

    const active = schedules.filter(s => s.status === "waiting" || s.status === "recording").length;
    badge.style.display = active > 0 ? "flex" : "none";
    count.textContent   = active;

    if (schedules.length === 0) {
        list.innerHTML = `<div class="sched-empty">No scheduled recordings.</div>`;
        return;
    }

    list.innerHTML = schedules.map(s => {
        const durStr = formatDur(s.dur);
        let stCls = "status-waiting";
        if (s.status === "recording")  stCls = "status-recording";
        if (s.status === "done")       stCls = "status-done";
        if (s.status === "cancelled")  stCls = "status-cancelled";
        if (s.status === "error")      stCls = "status-error";

        const canCancel = s.status === "waiting" || s.status === "recording";

        return `<div class="sched-item">
            <div class="sched-item-info">
                <span class="sched-id">${s.id}</span>
                <span class="sched-detail">${s.startStr}</span>
                <span class="sched-detail">Duration: ${durStr}</span>
                <span class="sched-detail">${s.config.resolution} · ${s.config.bitrate} Mbps · ${s.config.codec.toUpperCase()}</span>
            </div>
            <div class="sched-item-right">
                <span class="sched-status ${stCls}">${s.status.toUpperCase()}</span>
                ${canCancel ? `<button class="btn red sm" onclick="cancelSchedule('${s.id}')">✕ Cancel</button>` : ""}
            </div>
        </div>`;
    }).join("");
}

function formatDur(sec) {
    const h = Math.floor(sec / 3600);
    const m = Math.floor((sec % 3600) / 60);
    const s = sec % 60;
    return [h ? `${h}h` : "", m ? `${m}m` : "", s ? `${s}s` : ""].filter(Boolean).join(" ") || "0s";
}

// Poll schedule statuses
async function pollSchedules() {
    for (const s of schedules) {
        if (s.status !== "waiting" && s.status !== "recording") continue;
        const info = await apiGet(`/api/schedule/status/${s.id}`);
        if (info && info.status) {
            s.status = info.status;
        }
    }
    renderSchedules();
}
setInterval(pollSchedules, 5000);

// ============================================================
//  LIVE STREAM VIEWER
// ============================================================

function loadStreamFrame() {
    const frame   = document.getElementById("streamFrame");
    const holder  = document.getElementById("streamPlaceholder");
    const label   = document.getElementById("streamStatusLabel");
    const dot     = document.getElementById("recDot");
    const urlLbl  = document.getElementById("streamUrlLabel");
    const link    = document.getElementById("streamLink");

    frame.src               = STREAM_HLS_URL;
    frame.style.display     = "block";
    holder.style.display    = "none";
    label.textContent       = "LIVE";
    dot.classList.add("active");
    urlLbl.textContent      = STREAM_HLS_URL;
    link.href               = STREAM_HLS_URL;
    toast("Stream viewer loaded", "ok");
}

function clearStreamFrame() {
    const frame  = document.getElementById("streamFrame");
    const holder = document.getElementById("streamPlaceholder");
    const label  = document.getElementById("streamStatusLabel");
    const dot    = document.getElementById("recDot");
    const urlLbl = document.getElementById("streamUrlLabel");

    frame.src            = "";
    frame.style.display  = "none";
    holder.style.display = "flex";
    label.textContent    = "OFFLINE";
    dot.classList.remove("active");
    urlLbl.textContent   = "";
    toast("Stream viewer unloaded", "warn");
}
