# 🚀 CCTV Surveillance System for Renesas RZ/G3E

A modern web-based CCTV surveillance system developed for the **Renesas RZ/G3E SMARC EVK** and custom boards based on the RZ/G3E platform.

The project provides a complete solution for configuring the camera pipeline, controlling live streaming, recording video, scheduling recordings, and monitoring the system through a responsive web dashboard.

---

## ✨ Features

- 📷 Camera initialization using `media-ctl`
- 📡 Live video streaming using **GStreamer**
- 🎥 Local video recording
- ⚡ Simultaneous Streaming + Recording
- 🌐 MediaMTX integration for RTSP/HLS streaming
- 📅 Scheduled recording with configurable duration
- 📊 Live system status monitoring
- 🎛️ Dynamic pipeline configuration
  - Resolution selection
  - Bitrate control
  - H.264 / H.265 codec selection
- 🖥️ Responsive Web Dashboard
- 🔗 FastAPI REST API backend
- 🐧 Designed for Embedded Linux (Yocto)

---

# 📸 Dashboard

The dashboard provides an easy-to-use interface for controlling the complete CCTV pipeline.

### Features

- Camera Setup
- MediaMTX Control
- Live Streaming
- Video Recording
- Stream + Record
- Scheduled Recording
- Live Stream Viewer
- Real-time System Status

> **Add dashboard screenshots here**

```
docs/dashboard.png
docs/live_stream.png
docs/scheduler.png
```

---

# 🏗️ System Architecture

```text
                    +---------------------------+
                    |      Web Dashboard        |
                    | HTML • CSS • JavaScript   |
                    +------------+--------------+
                                 |
                             REST API
                                 |
                    +------------v--------------+
                    |      FastAPI Backend      |
                    +------------+--------------+
                                 |
          +----------------------+----------------------+
          |                      |                      |
          |                      |                      |
     Camera Setup          MediaMTX Server      GStreamer Pipeline
          |                      |                      |
          +----------------------+----------------------+
                                 |
                         Shell Scripts
                                 |
                     Renesas RZ/G3E Hardware
```

---

# 📁 Project Structure

```text
cctv/
│
├── backend/
│   └── app.py
│
├── frontend/
│   ├── index.html
│   ├── style.css
│   └── app.js
│
├── scripts/
│   ├── setup.sh
│   ├── start_stream.sh
│   ├── stop_stream.sh
│   ├── start_recording.sh
│   ├── stop_recording.sh
│   ├── stream_record.sh
│   ├── stop_stream_record.sh
│   ├── mediamtx_init.sh
│   ├── stop_mediamtx.sh
│   └── schedule_record.sh
│
├── recordings/
│
└── README.md
```

---

# ⚙️ Technology Stack

## Backend

- FastAPI
- Uvicorn
- Python 3
- Pydantic
- psutil

## Frontend

- HTML5
- CSS3
- Vanilla JavaScript

## Multimedia

- GStreamer
- MediaMTX
- media-ctl
- V4L2

## Platform

- Renesas RZ/G3E
- Yocto Linux
- ARM64

---

# 🖥️ Hardware Platform

- Renesas RZ/G3E SMARC EVK
- Custom RZ/G3E Board
- MIPI CSI Camera
- Gigabit Ethernet

---

# 📦 Software Requirements

- Python 3
- FastAPI
- Uvicorn
- Pydantic
- psutil
- GStreamer
- MediaMTX
- media-ctl
- v4l-utils

---

# 🚀 Getting Started

## Clone Repository

```bash
git clone https://github.com/<username>/cctv.git

cd cctv
```

---

## Install Python Dependencies

```bash
pip3 install fastapi uvicorn psutil pydantic
```

---

## Start Backend

```bash
cd backend

uvicorn app:app --host 0.0.0.0 --port 8000
```

---

## Start Frontend

```bash
cd frontend

python3 -m http.server 8080
```

---

## Open Dashboard

```
http://<BOARD_IP>:8080
```

Example

```
http://192.168.0.179:8080
```

---

# 🎛️ Dashboard Features

## Camera Setup

Initializes the MIPI CSI camera and configures the media pipeline.

---

## MediaMTX

Starts and stops the MediaMTX server.

---

## Live Streaming

Streams camera output through MediaMTX using GStreamer.

---

## Recording

Records encoded video locally.

---

## Stream + Record

Performs streaming and recording simultaneously.

---

## Scheduled Recording

Supports future recording schedules with configurable duration.

---

## Live Stream Viewer

Displays the HLS stream directly inside the dashboard.

---

## System Status

Displays

- Camera Status
- MediaMTX Status
- Streaming Status
- Recording Status
- Scheduled Jobs

---

# 📡 REST API

## Camera

```
POST /api/setup/start
```

---

## MediaMTX

```
POST /api/mediamtx/start

POST /api/mediamtx/stop
```

---

## Streaming

```
POST /api/stream/start

POST /api/stream/stop
```

---

## Recording

```
POST /api/record/start

POST /api/record/stop
```

---

## Stream + Record

```
POST /api/streamrecord/start

POST /api/streamrecord/stop
```

---

## Scheduled Recording

```
POST /api/schedule/add

POST /api/schedule/cancel/{id}

GET /api/schedule/list

GET /api/schedule/status/{id}
```

---

## Status

```
GET /api/status
```

---

# 🎬 Streaming Pipeline

The application uses the following software stack:

```
Camera
   │
media-ctl
   │
GStreamer
   │
Hardware Encoder
   │
MediaMTX
   │
RTSP / HLS
   │
Web Dashboard
```

Pipeline parameters can be configured dynamically from the dashboard.

- Resolution
- Bitrate
- Codec (H.264 / H.265)

---

# 🌟 Future Improvements

- Multi-camera support
- User authentication
- Motion detection
- AI Object Detection (DRP-AI)
- Face Recognition
- ONVIF Support
- Email Alerts
- Cloud Storage
- Docker Deployment
- Systemd Services
- Performance Monitoring
- WebRTC Streaming

---

# 🧪 Development & Testing

This project was developed and tested on:

- Renesas RZ/G3E SMARC EVK
- Custom RZ/G3E Board
- Yocto Linux
- Embedded ARM64 Platform

Key development activities included:

- Camera bring-up using media-ctl
- Hardware-accelerated GStreamer pipelines
- FastAPI backend development
- Responsive frontend development
- MediaMTX integration
- Embedded Linux debugging
- Yocto-based deployment
- Integration testing on custom hardware

---

# 🤝 Contributing

Contributions are welcome!

If you'd like to improve this project:

1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Open a Pull Request

---

# 📄 License

This project is licensed under the MIT License.

---

# 👨‍💻 Author

**Kashish Thakur**

Embedded Software Engineer | Embedded Linux | Computer Vision | Edge AI

### Interests

- Embedded Linux
- Yocto
- Renesas RZ Series
- GStreamer
- FastAPI
- Computer Vision
- Edge AI
- Embedded Multimedia Systems

---

## ⭐ Support

If you found this project helpful, please consider giving it a ⭐ on GitHub.

It motivates further development and helps others discover the project.