#!/bin/bash
# ─────────────────────────────────────────────────────────────────────────────
# jenkins-setup.sh  —  Bootstrap Jenkins, SonarQube, Trivy on a fresh EC2
# Run once on the Jenkins EC2 as root: sudo bash jenkins-setup.sh
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

echo "═══════════════════════════════════════════"
echo "  Music Player CI/CD — EC2 Bootstrap"
echo "═══════════════════════════════════════════"

# ── 1. System Updates ─────────────────────────────────────────────────────────
apt-get update -y && apt-get upgrade -y

# ── 2. Java (Jenkins dependency) ──────────────────────────────────────────────
apt-get install -y openjdk-17-jdk
java -version

# ── 3. Jenkins ────────────────────────────────────────────────────────────────
curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2023.key \
    | tee /usr/share/keyrings/jenkins-keyring.asc > /dev/null

echo "deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc] \
    https://pkg.jenkins.io/debian-stable binary/" \
    | tee /etc/apt/sources.list.d/jenkins.list

apt-get update -y
apt-get install -y jenkins

systemctl enable jenkins
systemctl start jenkins

echo "Jenkins initial password:"
cat /var/lib/jenkins/secrets/initialAdminPassword

# ── 4. Docker ─────────────────────────────────────────────────────────────────
apt-get install -y ca-certificates curl gnupg lsb-release

install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg

echo "deb [arch=$(dpkg --print-architecture) \
    signed-by=/etc/apt/keyrings/docker.gpg] \
    https://download.docker.com/linux/ubuntu \
    $(lsb_release -cs) stable" \
    | tee /etc/apt/sources.list.d/docker.list

apt-get update -y
apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin

# Allow jenkins user to run docker
usermod -aG docker jenkins
systemctl enable docker
systemctl start docker

# ── 5. Trivy ──────────────────────────────────────────────────────────────────
curl -sfL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh \
    | sh -s -- -b /usr/local/bin v0.51.0

trivy --version

# ── 6. SonarQube Scanner ─────────────────────────────────────────────────────
SONAR_VERSION="5.0.1.3006"
wget -q "https://binaries.sonarsource.com/Distribution/sonar-scanner-cli/sonar-scanner-cli-${SONAR_VERSION}-linux.zip"
unzip -q "sonar-scanner-cli-${SONAR_VERSION}-linux.zip" -d /opt/
ln -sf "/opt/sonar-scanner-${SONAR_VERSION}-linux/bin/sonar-scanner" /usr/local/bin/sonar-scanner
rm "sonar-scanner-cli-${SONAR_VERSION}-linux.zip"

sonar-scanner --version

# ── 7. Node.js 18 ─────────────────────────────────────────────────────────────
curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
apt-get install -y nodejs

node -v && npm -v

# ── 8. AWS CLI (for ECR push if using AWS ECR) ────────────────────────────────
apt-get install -y awscli
aws --version

echo ""
echo "═══════════════════════════════════════════"
echo "  Bootstrap complete! Next steps:"
echo "  1. Open http://<EC2-IP>:8080 for Jenkins"
echo "  2. Install plugins: Git, Docker, SonarQube, SSH Agent, Pipeline"
echo "  3. Configure credentials (see docs/SETUP.md)"
echo "  4. Start SonarQube: docker run -d -p 9000:9000 sonarqube:lts-community"
echo "═══════════════════════════════════════════"
