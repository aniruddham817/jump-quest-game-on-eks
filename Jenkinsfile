// Declarative pipeline for the Jump Quest game image:
// sanity-check the page -> build -> smoke-test the container ->
// push to Docker Hub -> commit the new tag into k8s/deployment.yaml.
// Applying that manifest (kubectl or a GitOps tool) is what deploys.
//
// Jenkins prerequisites:
//   - Plugins: Pipeline, Git
//   - Docker available to the Jenkins agent
//   - Credentials:
//       dockerhub-credentials  (username/password for Docker Hub)
//       github-credentials     (username + personal access token with
//                               repo write access, for the manifest bump)

pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '20'))
    }

    environment {
        IMAGE_NAME   = 'aniruddham817/jump-quest-game-on-eks'
        IMAGE_TAG    = "${env.BUILD_NUMBER}"
        MANIFEST     = 'k8s/deployment.yaml'
        GIT_REPO_URL = 'https://github.com/aniruddham817/jump-quest-game-on-eks.git'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Check game page') {
            steps {
                // The whole game ships as one file; make sure it is
                // present and actually contains the canvas + script.
                sh '''
                    test -s game/index.html
                    grep -q '<canvas id="game"' game/index.html
                    grep -q 'requestAnimationFrame' game/index.html
                    echo "game/index.html looks complete"
                '''
            }
        }

        stage('Build image') {
            steps {
                sh "docker build -t ${IMAGE_NAME}:${IMAGE_TAG} -t ${IMAGE_NAME}:latest ."
            }
        }

        stage('Smoke test') {
            steps {
                sh '''
                    docker rm -f jump-quest-smoke >/dev/null 2>&1 || true
                    docker run -d --name jump-quest-smoke -p 18080:80 "$IMAGE_NAME:$IMAGE_TAG"
                    trap "docker rm -f jump-quest-smoke >/dev/null 2>&1 || true" EXIT
                    for i in $(seq 1 15); do
                        if wget -qO- http://127.0.0.1:18080/healthz | grep -q ok; then
                            wget -qO- http://127.0.0.1:18080/ | grep -q 'Jump Quest'
                            echo "container serves the game"
                            exit 0
                        fi
                        sleep 1
                    done
                    echo "container did not answer /healthz"
                    docker logs jump-quest-smoke || true
                    exit 1
                '''
            }
        }

        stage('Push image') {
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'dockerhub-credentials',
                    usernameVariable: 'DOCKER_USER',
                    passwordVariable: 'DOCKER_PASS'
                )]) {
                    sh '''
                        echo "$DOCKER_PASS" | docker login -u "$DOCKER_USER" --password-stdin
                        docker push "$IMAGE_NAME:$IMAGE_TAG"
                        docker push "$IMAGE_NAME:latest"
                        docker logout
                    '''
                }
            }
        }

        stage('Update manifest in Git') {
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'github-credentials',
                    usernameVariable: 'GIT_USER',
                    passwordVariable: 'GIT_TOKEN'
                )]) {
                    sh '''
                        git config user.name "jenkins"
                        git config user.email "jenkins@localhost"

                        sed -i "s|image: ${IMAGE_NAME}:.*|image: ${IMAGE_NAME}:${IMAGE_TAG}|" "${MANIFEST}"
                        grep "image:" "${MANIFEST}"

                        if git diff --quiet -- "${MANIFEST}"; then
                            echo "manifest already at ${IMAGE_TAG}, nothing to commit"
                            exit 0
                        fi

                        git add "${MANIFEST}"
                        git commit -m "ci: release jump-quest ${IMAGE_TAG} [skip ci]"
                        git push "https://${GIT_USER}:${GIT_TOKEN}@${GIT_REPO_URL#https://}" HEAD:main
                    '''
                }
            }
        }
    }

    post {
        always {
            sh "docker rmi ${IMAGE_NAME}:${IMAGE_TAG} ${IMAGE_NAME}:latest || true"
        }
        success {
            echo "Pushed ${IMAGE_NAME}:${IMAGE_TAG} and updated ${MANIFEST}."
        }
        failure {
            echo 'Pipeline failed before release; the running game is unchanged.'
        }
    }
}
