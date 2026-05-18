# 🎵 Music Player App — CI/CD Pipeline on AWS EC2

> **Stack:** Node.js + Express · MySQL · Nginx · Docker · Jenkins · SonarQube · Trivy · GitHub Webhooks · AWS EC2

---

## 📁 Repository Structure

```
music-player-cicd/
├── client/                         # Frontend (HTML/CSS/JS + static assets)
│   ├── index.html
│   ├── main.css
│   ├── main.js
│   └── assets/
│       ├── songs/music/            # .mp3 files
│       └── images/images/          # Album art
│
├── server/                         # Node.js + Express backend
│   ├── server.js                   # App entrypoint (with /health endpoint)
│   ├── db.js                       # MySQL connection (env-var driven)
│   ├── package.json
│   ├── routes/songs.js
│   ├── controllers/songsController.js
│   └── tests/api.test.js           # Jest unit tests
│
├── database/
│   └── music_app.sql               # Schema + seed data
│
├── docker/
│   ├── Dockerfile.backend          # Multi-stage Node.js image
│   └── Dockerfile.frontend         # Nginx image serving client/
│
├── nginx/
│   └── nginx.conf                  # Reverse-proxy /songs → backend
│
├── sonarqube/
│   └── sonar-project.properties    # SonarQube project config
│
├── scripts/
│   ├── jenkins-setup.sh            # EC2 bootstrap (run once)
│   └── deploy.sh                   # Remote deploy script (called by Jenkins)
│
├── .github/workflows/
│   └── ci.yml                      # GitHub Actions (PR checks)
│
├── Jenkinsfile                     # Full Jenkins pipeline definition
├── docker-compose.yml              # Orchestrates all services
└── README.md                       # This file
```

---

## 🏗️ Architecture

```
Developer → GitHub Push
               │
               ▼ Webhook
          ┌─────────────────────────────────────────────────────────┐
          │  Jenkins Pipeline (EC2 Jenkins Server)                   │
          │                                                           │
          │  1. Checkout   → git clone                               │
          │  2. Test       → npm test (Jest + coverage)              │
          │  3. SonarQube  → static analysis + quality gate          │
          │  4. Docker     → build backend & frontend images         │
          │  5. Trivy      → scan images for CVEs                    │
          │  6. Push       → push to Docker registry (ECR/DockerHub) │
          │  7. Deploy     → SSH into App EC2, docker compose up     │
          │  8. Smoke Test → curl /health                            │
          └─────────────────────────────────────────────────────────┘
               │
               ▼ SSH deploy
          ┌─────────────────────────┐
          │  App EC2 (AWS)          │
          │  ┌──────────────────┐   │
          │  │ Nginx (port 80)  │   │
          │  │  frontend        │   │
          │  └────────┬─────────┘   │
          │           │ proxy       │
          │  ┌────────▼─────────┐   │
          │  │ Node.js backend  │   │
          │  │  (port 3000)     │   │
          │  └────────┬─────────┘   │
          │           │             │
          │  ┌────────▼─────────┐   │
          │  │  MySQL (3306)    │   │
          │  └──────────────────┘   │
          └─────────────────────────┘
```

---

## 🚀 Quick Start

### Step 1 — Clone & Push to GitHub

```bash
git clone https://github.com/<your-username>/music-player-cicd.git
cd music-player-cicd

# Copy your app files in
cp -r /path/to/your/final_music_player_app/client ./
cp -r /path/to/your/final_music_player_app/database ./

git add .
git commit -m "Initial commit: music player app + CI/CD"
git push origin main
```

---

### Step 2 — Provision EC2 Instances

Create **2 EC2 instances** on AWS (Ubuntu 22.04, t2.medium recommended):

| Instance | Purpose | Open Ports |
|---|---|---|
| `jenkins-server` | Jenkins + SonarQube | 22, 8080, 9000 |
| `app-server` | Docker app | 22, 80, 3000 |

**Security Group rules for jenkins-server:**
- Port 22 — SSH (your IP)
- Port 8080 — Jenkins UI (your IP)
- Port 9000 — SonarQube UI (your IP)

**Security Group rules for app-server:**
- Port 22 — SSH (jenkins-server private IP)
- Port 80 — HTTP (0.0.0.0/0)

---

### Step 3 — Bootstrap Jenkins EC2

```bash
ssh -i your-key.pem ubuntu@<JENKINS-EC2-IP>

# Upload and run the setup script
curl -O https://raw.githubusercontent.com/<you>/music-player-cicd/main/scripts/jenkins-setup.sh
sudo bash jenkins-setup.sh
```

This installs: **Jenkins · Docker · Trivy · SonarQube Scanner · Node.js · AWS CLI**

---

### Step 4 — Start SonarQube (on Jenkins EC2)

```bash
docker run -d \
  --name sonarqube \
  -p 9000:9000 \
  -v sonarqube_data:/opt/sonarqube/data \
  sonarqube:lts-community
```

1. Open `http://<JENKINS-EC2-IP>:9000`
2. Login: `admin / admin` → change password
3. **Create project** → name: `music-player`
4. **Generate token** → copy it (used as `sonar-token` credential in Jenkins)

---

### Step 5 — Configure Jenkins

**Install Plugins** (Manage Jenkins → Plugin Manager):
- Pipeline
- Git
- GitHub Integration
- Docker Pipeline
- SonarQube Scanner
- SSH Agent
- HTML Publisher

**Add Credentials** (Manage Jenkins → Credentials → Global):

| ID | Type | Value |
|---|---|---|
| `docker-registry-url` | Secret text | Your ECR/DockerHub URL |
| `docker-registry-creds` | Username/Password | Registry credentials |
| `sonar-token` | Secret text | SonarQube token |
| `sonar-host-url` | Secret text | `http://<JENKINS-IP>:9000` |
| `ec2-host` | Secret text | App EC2 public IP |
| `ec2-ssh-key` | SSH private key | PEM key for app EC2 |

**Configure SonarQube Server** (Manage Jenkins → Configure System):
- Name: `SonarQube`
- URL: `http://<JENKINS-EC2-IP>:9000`
- Token: select `sonar-token` credential

---

### Step 6 — Create Jenkins Pipeline Job

1. New Item → **Pipeline** → name: `music-player`
2. **Build Triggers** → check "GitHub hook trigger for GITScm polling"
3. **Pipeline** → Definition: `Pipeline script from SCM`
   - SCM: Git
   - Repo URL: `https://github.com/<you>/music-player-cicd.git`
   - Branch: `*/main`
   - Script Path: `Jenkinsfile`
4. Save

---

### Step 7 — Configure GitHub Webhook

In your GitHub repo → **Settings → Webhooks → Add webhook:**

- Payload URL: `http://<JENKINS-EC2-IP>:8080/github-webhook/`
- Content type: `application/json`
- Events: **Just the push event**
- Active: ✅

---

### Step 8 — Prepare App EC2

```bash
ssh -i your-key.pem ubuntu@<APP-EC2-IP>

# Install Docker
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker ubuntu

# Create deploy directory
mkdir -p ~/music-player
```

---

### Step 9 — Trigger First Build

```bash
# Push any change to main
git commit --allow-empty -m "trigger: first pipeline run"
git push origin main
```

Watch Jenkins at `http://<JENKINS-EC2-IP>:8080` 🎉

---

## 🔧 Environment Variables

Create `.env` on the App EC2 at `~/music-player/.env`:

```env
MYSQL_ROOT_PASSWORD=your_strong_root_password
MYSQL_USER=music_user
MYSQL_PASSWORD=your_strong_user_password
```

---

## 🛡️ Trivy Scan Policy

The pipeline scans both images for **HIGH** and **CRITICAL** CVEs.
- CRITICAL vulnerabilities will **fail the build** by default.
- Reports are archived as `trivy-backend-report.json` and `trivy-frontend-report.json`.
- To change the threshold, edit `--severity` in the Jenkinsfile Stage 6.

---

## 📊 SonarQube Quality Gate

Default quality gate checks:
- Code coverage > 60%
- No new bugs
- No new critical vulnerabilities
- Duplicated lines < 3%

Customize at: `http://<JENKINS-IP>:9000` → Quality Gates

---

## 🔄 Pipeline Flow Summary

```
git push → GitHub Webhook → Jenkins
    │
    ├─ 1. Checkout
    ├─ 2. npm ci + npm test (Jest)
    ├─ 3. sonar-scanner (SonarQube)
    ├─ 4. Quality Gate check (pass/fail)
    ├─ 5. docker build (backend + frontend)
    ├─ 6. trivy image scan (CVE check)
    ├─ 7. docker push (registry)
    ├─ 8. SSH → EC2 → docker compose up
    └─ 9. curl /health (smoke test)
```
