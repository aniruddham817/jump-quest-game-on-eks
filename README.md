# Jump Quest — a mini platformer on AWS EKS

**Jump Quest** is a small, original HTML5 canvas platformer game built
by **Aniruddha Mule** ([@aniruddham817](https://github.com/aniruddham817))
and deployed to Amazon EKS. The game itself is a single self-contained
HTML file — all art is drawn with canvas shapes, there are no image or
audio assets — served by nginx from a Docker container, built by a
Jenkins pipeline, and run on Kubernetes.

**How to play:** move with ← → or A/D, jump with ↑, W or Space (touch
buttons appear on mobile). Collect the stars, stomp or dodge the
patrolling blobs, mind the gaps, and reach the flag. You have 3 lives.

## Screenshots

![Jump Quest game running locally in the browser](docs/screenshots/game.png)

*Jump Quest game running locally in the browser.*

![Later gameplay: 6 of 12 stars collected, score 750](docs/screenshots/gameplay-advanced.png)

*Later gameplay: 6 of 12 stars collected, score 750.*

![Win screen after reaching the flag with all 12 stars](docs/screenshots/game-won.png)

*Win screen after reaching the flag with all 12 stars.*

![Deployment architecture: Jenkins, registry, Terraform and EKS](docs/screenshots/architecture.png)

*Deployment architecture: Jenkins, registry, Terraform and EKS.*

## Architecture

```mermaid
flowchart LR
    DEV[Developer] -->|git push| GH[GitHub repo]
    GH -->|webhook / poll| JENKINS[Jenkins pipeline]
    JENKINS -->|docker build + smoke test| IMG[nginx image with game]
    JENKINS -->|push image| HUB[Docker Hub]
    JENKINS -->|commit new image tag| GH
    GH -->|kubectl apply / GitOps sync| EKS[Amazon EKS]
    HUB -->|image pull| EKS
    EKS -->|LoadBalancer service| PLAYER[Players in a browser]
    TF[Terraform] -->|provisions VPC + cluster| EKS
```

## Tech stack

| Area | Tools |
| --- | --- |
| Game | HTML5 canvas + vanilla JavaScript (one file, no assets, no libraries) |
| Web server | nginx (Alpine) |
| Container | Docker |
| CI | Jenkins declarative pipeline with container smoke test |
| Registry | Docker Hub |
| Orchestration | Kubernetes on Amazon EKS (managed node group) |
| Infrastructure | Terraform (plain AWS resources, no external modules) |

## How it works

- **The game** (`game/index.html`) runs entirely in the browser: a
  `requestAnimationFrame` loop applies gravity, platform collision,
  a scrolling camera, star collection, patrolling enemies you can
  stomp, lives/score HUD, and win/game-over states. Because it is one
  static file, hosting it is trivial and it scales to any number of
  players without server-side state.
- **The image** copies that file and a small nginx config into
  `nginx:1.27-alpine`. The config adds a `/healthz` endpoint for
  Kubernetes probes and disables caching of the game page so players
  always get the latest deploy.
- **The pipeline** (`Jenkinsfile`) checks the game file, builds the
  image, actually runs the container and curls `/healthz` and `/`
  before pushing anything, then tags the image with the build number,
  pushes it to Docker Hub, and commits the new tag into
  `k8s/deployment.yaml`.
- **The cluster** is defined in `terraform/`: a VPC with public and
  private subnets across two AZs, a NAT gateway, an EKS cluster with
  its IAM roles, and a small managed node group. The game runs as two
  replicas behind a `LoadBalancer` service.

## Repository layout

```
.
├── game/
│   └── index.html           # the complete game (HTML + CSS + JS)
├── nginx.conf               # static serving + /healthz
├── Dockerfile
├── Jenkinsfile              # check → build → smoke test → push → bump tag
├── k8s/
│   ├── namespace.yaml
│   ├── deployment.yaml      # 2 replicas, image tag managed by Jenkins
│   └── service.yaml         # LoadBalancer on port 80
└── terraform/
    ├── main.tf              # provider, locals, optional S3 backend
    ├── variables.tf
    ├── network.tf           # VPC, subnets, NAT, route tables
    ├── cluster.tf           # EKS cluster, node group, IAM roles
    ├── outputs.tf
    └── terraform.tfvars.example
```

## Setup / deploy

### Prerequisites

- AWS account with credentials configured (`aws configure`)
- Terraform >= 1.5, `kubectl`, Docker, Git
- A Jenkins server with the Pipeline and Git plugins and Docker
  available to the agent (only needed for the pipeline path)
- Docker Hub and GitHub accounts (only needed for the pipeline path)

> **Cost note:** EKS, the NAT gateway and the load balancer all bill by
> the hour. Run `terraform destroy` when you are done playing.

### 1. Play locally — no setup at all

Open `game/index.html` in any modern browser. That is the whole game.

### 2. Run it in Docker

```bash
docker build -t jump-quest .
docker run --rm -p 8080:80 jump-quest
# open http://localhost:8080
```

### 3. Provision the cluster

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # adjust region/sizes
cp backend.hcl.example backend.hcl   # fill in your S3 bucket + DynamoDB lock table
terraform init -backend-config=backend.hcl
terraform plan
terraform apply
aws eks update-kubeconfig --region ap-south-1 --name jump-quest-cluster
kubectl get nodes
```

### 4. Deploy the game

Build and push your own image (or let Jenkins do it, step 5), update
the `image:` line in `k8s/deployment.yaml` to match, then:

```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl -n jump-quest get pods,svc
# open the EXTERNAL-IP / hostname of the service in a browser
```

### 5. Configure Jenkins (optional, for CI)

1. Create credentials:
   - `dockerhub-credentials` — Docker Hub username/password (or token)
   - `github-credentials` — GitHub username + personal access token
     with repo write access (used for the manifest commit)
2. Create a pipeline job from SCM pointing at this repository
   (`Jenkinsfile` at the root) and add a GitHub webhook or SCM polling.
3. Push a change: Jenkins builds, smoke-tests, pushes the image and
   commits the new tag. Re-apply the manifests (or point a GitOps tool
   such as ArgoCD at `k8s/`) to roll it out.

### 6. Clean up

```bash
kubectl delete -f k8s/
cd terraform && terraform destroy
```

## What I learned

- **A static game is the easiest possible Kubernetes workload** — no
  state, no database, no sessions — which makes it a great vehicle for
  learning the deployment machinery around it.
- **Smoke-test the artifact, not just the build.** Running the built
  container and checking `/healthz` plus the page content catches
  broken nginx configs and missing files before anything is pushed.
- **Probes need a real endpoint.** A dedicated `/healthz` that returns
  `ok` is cheaper and clearer than probing the game page itself.
- **Cache headers are part of deploying.** Without `no-cache` on the
  HTML, players keep running yesterday's build after a release.
- **EKS subnet tags decide where load balancers go** — the
  `kubernetes.io/role/elb` tag on public subnets is doing quiet but
  essential work.
- **Canvas games are just a physics loop**: gravity, axis-separated
  collision against rectangles, and a camera offset get you a
  playable platformer in a few hundred lines.

## Inspiration & Credits

The idea of containerising a small browser game and running it on
Kubernetes/EKS was inspired by
[abhipraydhoble/Project-Super-Mario](https://github.com/abhipraydhoble/Project-Super-Mario)
— concept inspiration only. **Jump Quest is Aniruddha Mule's own
original game**: the code, level layout, characters and artwork in
this repository were written and drawn from scratch for learning, and
contain no assets, names or code from that project or from any
commercial game. Credit to the original author for sharing the
deployment idea publicly.

## License

MIT. Use it, fork it, make your own levels.
