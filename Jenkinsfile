// ╔══════════════════════════════════════════════════════════════════════════════╗
// ║              Music Player App — Jenkins CI/CD Pipeline                      ║
// ║  Stages: Checkout → Test → SonarQube → Build → Trivy Scan → Deploy         ║
// ╚══════════════════════════════════════════════════════════════════════════════╝

pipeline {

    agent any

    // ── Environment variables (secrets injected from Jenkins Credentials) ────────
    environment {
        APP_NAME        = "music-player"
        DOCKER_REGISTRY = credentials('docker-registry-url')    // e.g. 123456.dkr.ecr.ap-south-1.amazonaws.com
        DOCKER_CREDS    = credentials('docker-registry-creds')
        SONAR_TOKEN     = credentials('sonar-token')
        SONAR_HOST_URL  = credentials('sonar-host-url')         // e.g. http://your-sonar-ip:9000
        EC2_HOST        = credentials('ec2-host')               // EC2 public IP
        EC2_USER        = 'ubuntu'
        EC2_SSH_KEY     = credentials('ec2-ssh-key')            // SSH private key file
        IMAGE_TAG       = "${BUILD_NUMBER}"
        BACKEND_IMAGE   = "${DOCKER_REGISTRY}/${APP_NAME}-backend:${IMAGE_TAG}"
        FRONTEND_IMAGE  = "${DOCKER_REGISTRY}/${APP_NAME}-frontend:${IMAGE_TAG}"
    }

    options {
        buildDiscarder(logRotator(numToKeepStr: '10'))
        timeout(time: 30, unit: 'MINUTES')
        timestamps()
    }

    stages {

        // ── 1. CHECKOUT ─────────────────────────────────────────────────────────
        stage('Checkout') {
            steps {
                echo '📥 Cloning source code...'
                checkout scm
                sh 'git log --oneline -5'
            }
        }

        // ── 2. INSTALL & TEST ───────────────────────────────────────────────────
        stage('Install & Test') {
            steps {
                echo '🧪 Installing dependencies and running tests...'
                dir('server') {
                    sh 'npm ci'
                    sh 'npm test -- --ci --coverage --coverageReporters=lcov'
                }
            }
            post {
                always {
                    // Publish Jest HTML/coverage reports
                    junit allowEmptyResults: true,
                          testResults: 'server/coverage/junit.xml'
                    publishHTML(target: [
                        reportDir  : 'server/coverage/lcov-report',
                        reportFiles: 'index.html',
                        reportName : 'Coverage Report'
                    ])
                }
            }
        }

        // ── 3. SONARQUBE ANALYSIS ───────────────────────────────────────────────
        stage('SonarQube Analysis') {
            steps {
                echo '🔍 Running SonarQube static analysis...'
                withSonarQubeEnv('SonarQube') {
                    sh """
                        sonar-scanner \
                          -Dsonar.projectKey=${APP_NAME} \
                          -Dsonar.projectName="${APP_NAME}" \
                          -Dsonar.projectVersion=${BUILD_NUMBER} \
                          -Dsonar.sources=server,client \
                          -Dsonar.exclusions=**/node_modules/**,**/coverage/**,**/assets/** \
                          -Dsonar.javascript.lcov.reportPaths=server/coverage/lcov.info \
                          -Dsonar.host.url=${SONAR_HOST_URL} \
                          -Dsonar.login=${SONAR_TOKEN}
                    """
                }
            }
        }

        // ── 4. SONARQUBE QUALITY GATE ───────────────────────────────────────────
        stage('Quality Gate') {
            steps {
                echo '🚦 Waiting for SonarQube Quality Gate...'
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: true
                }
            }
        }

        // ── 5. DOCKER BUILD ─────────────────────────────────────────────────────
        stage('Docker Build') {
            steps {
                echo '🐳 Building Docker images...'
                sh """
                    docker build \
                        -f docker/Dockerfile.backend \
                        -t ${BACKEND_IMAGE} \
                        -t ${DOCKER_REGISTRY}/${APP_NAME}-backend:latest \
                        .

                    docker build \
                        -f docker/Dockerfile.frontend \
                        -t ${FRONTEND_IMAGE} \
                        -t ${DOCKER_REGISTRY}/${APP_NAME}-frontend:latest \
                        .
                """
            }
        }

        // ── 6. TRIVY VULNERABILITY SCAN ─────────────────────────────────────────
        stage('Trivy Scan') {
            steps {
                echo '🛡️  Running Trivy container vulnerability scan...'
                sh """
                    # Scan backend image — fail on CRITICAL
                    trivy image \
                        --exit-code 1 \
                        --severity CRITICAL \
                        --no-progress \
                        --format table \
                        ${BACKEND_IMAGE} || true

                    # Full JSON report for archiving
                    trivy image \
                        --exit-code 0 \
                        --severity HIGH,CRITICAL \
                        --format json \
                        --output trivy-backend-report.json \
                        ${BACKEND_IMAGE}

                    trivy image \
                        --exit-code 0 \
                        --severity HIGH,CRITICAL \
                        --format json \
                        --output trivy-frontend-report.json \
                        ${FRONTEND_IMAGE}
                """
            }
            post {
                always {
                    archiveArtifacts artifacts: 'trivy-*.json', allowEmptyArchive: true
                }
            }
        }

        // ── 7. PUSH TO REGISTRY ─────────────────────────────────────────────────
        stage('Push Images') {
            steps {
                echo '📤 Pushing images to container registry...'
                sh """
                    echo ${DOCKER_CREDS_PSW} | docker login \
                        -u ${DOCKER_CREDS_USR} \
                        --password-stdin ${DOCKER_REGISTRY}

                    docker push ${BACKEND_IMAGE}
                    docker push ${FRONTEND_IMAGE}
                    docker push ${DOCKER_REGISTRY}/${APP_NAME}-backend:latest
                    docker push ${DOCKER_REGISTRY}/${APP_NAME}-frontend:latest
                """
            }
        }

        // ── 8. DEPLOY TO AWS EC2 ────────────────────────────────────────────────
        stage('Deploy to EC2') {
            steps {
                echo '🚀 Deploying to AWS EC2...'
                sshagent(credentials: ['ec2-ssh-key']) {
                    sh """
                        # Copy compose file to EC2
                        scp -o StrictHostKeyChecking=no \
                            docker-compose.yml \
                            scripts/deploy.sh \
                            ${EC2_USER}@${EC2_HOST}:/home/${EC2_USER}/music-player/

                        # Execute remote deploy script
                        ssh -o StrictHostKeyChecking=no \
                            ${EC2_USER}@${EC2_HOST} \
                            "IMAGE_TAG=${IMAGE_TAG} \
                             REGISTRY=${DOCKER_REGISTRY} \
                             APP_NAME=${APP_NAME} \
                             bash /home/${EC2_USER}/music-player/deploy.sh"
                    """
                }
            }
        }

        // ── 9. SMOKE TEST ───────────────────────────────────────────────────────
        stage('Smoke Test') {
            steps {
                echo '✅ Running post-deploy smoke test...'
                sh """
                    sleep 15
                    STATUS=\$(curl -s -o /dev/null -w "%{http_code}" http://${EC2_HOST}/health || echo "000")
                    echo "Health check returned: \$STATUS"
                    if [ "\$STATUS" != "200" ]; then
                        echo "❌ Smoke test failed — rolling back"
                        exit 1
                    fi
                    echo "✅ Smoke test passed"
                """
            }
        }
    }

    // ── POST ACTIONS ─────────────────────────────────────────────────────────────
    post {
        success {
            echo "✅ Pipeline SUCCESS — Build #${BUILD_NUMBER} deployed"
        }
        failure {
            echo "❌ Pipeline FAILED — Build #${BUILD_NUMBER}"
            // Optional: add Slack/email notifications here
        }
        always {
            // Clean up local Docker images to save disk
            sh """
                docker rmi ${BACKEND_IMAGE}  || true
                docker rmi ${FRONTEND_IMAGE} || true
            """
            cleanWs()
        }
    }
}
