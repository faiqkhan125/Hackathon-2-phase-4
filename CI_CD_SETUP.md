# CI/CD Setup Guide

This guide explains how to set up automatic Docker image builds and push to container registries.

## GitHub Actions Workflow

### Location
`.github/workflows/build-and-push.yml`

### Features
- Builds backend and frontend images on push to `main`, `develop`, or git tags
- Pushes to GitHub Container Registry (`ghcr.io`) by default
- Uses Docker Buildx for multi-platform builds (optional)
- Caches layers using GitHub Actions cache for faster builds
- Triggered on:
  - Push to `main` or `develop` branches
  - Git tags (e.g., `v1.0.0`)
  - Pull requests (builds only, no push)
  - Manual trigger (workflow_dispatch)

### Setup Instructions (GitHub)

1. **Ensure GitHub Actions is enabled**
   - Go to your repo → Settings → Actions → General
   - Allow actions to read and write to the repo

2. **No secrets needed for ghcr.io**
   - GitHub Actions uses `GITHUB_TOKEN` automatically (available in all workflows)
   - Permissions are already set in the workflow

3. **Optional: Add Docker Hub credentials** (for Docker Hub registry)
   - Go to repo Settings → Secrets and variables → Actions
   - Add two secrets:
     - `DOCKERHUB_USERNAME`: Your Docker Hub username
     - `DOCKERHUB_TOKEN`: Your Docker Hub personal access token
   - Uncomment the "Log in to Docker Hub" step in the workflow

4. **Run the workflow**
   - Push to `main` or `develop` branch (or create a tag)
   - Go to Actions tab → "Build and Push Docker Images"
   - Watch the build progress

5. **Access built images**
   - ghcr.io: `ghcr.io/<username>/todo-app/todo-backend:latest`
   - Docker Hub: `<username>/todo-backend:latest` (if configured)

### Image Tagging

Images are automatically tagged with:
- `latest` (on main branch)
- Git branch name (e.g., `develop`, `main`)
- Git commit SHA (short 7-char)
- Semantic version (if tagged as `v1.0.0`, tags `1.0.0`, `1.0`, `latest`)

Example output for main branch:
```
ghcr.io/myuser/todo-app/todo-backend:main
ghcr.io/myuser/todo-app/todo-backend:sha-a1b2c3d
ghcr.io/myuser/todo-app/todo-backend:latest
```

---

## GitLab CI/CD Pipeline

### Location
`.gitlab-ci.yml`

### Features
- Builds backend and frontend images on push to `main`, `develop`, or tags
- Pushes to GitLab Container Registry
- Automatic retry on build failures
- No additional setup needed (uses GitLab's native registry)

### Setup Instructions (GitLab)

1. **Enable GitLab CI/CD**
   - Go to your repo → Settings → CI/CD
   - Ensure "CI/CD pipelines" is enabled

2. **No secrets needed**
   - GitLab CI/CD automatically provides:
     - `$CI_REGISTRY` (registry.gitlab.com)
     - `$CI_REGISTRY_USER` (your GitLab username)
     - `$CI_REGISTRY_PASSWORD` (auto-generated token)
     - `$CI_REGISTRY_IMAGE` (your registry path)

3. **Run the pipeline**
   - Push to `main`, `develop`, or create a tag
   - Go to CI/CD → Pipelines
   - Watch jobs execute

4. **Access built images**
   - `registry.gitlab.com/<group>/<project>/todo-backend:latest`
   - `registry.gitlab.com/<group>/<project>/todo-backend:<commit-sha>`

---

## Using Built Images in Minikube (Local)

### Pull from registry into Minikube

```bash
# Option 1: Let Minikube pull from registry (requires credentials)
helm install my-todo ./charts/todo-app-chart \
  --set image.backend.repository=ghcr.io/myuser/todo-app/todo-backend \
  --set image.backend.tag=latest \
  --set image.frontend.repository=ghcr.io/myuser/todo-app/todo-frontend \
  --set image.frontend.tag=latest

# Option 2: Load image into Minikube (if built locally first)
docker pull ghcr.io/myuser/todo-app/todo-backend:latest
minikube image load ghcr.io/myuser/todo-app/todo-backend:latest
minikube image load ghcr.io/myuser/todo-app/todo-frontend:latest

# Then deploy (use pullPolicy=Never if loaded into minikube)
helm install my-todo ./charts/todo-app-chart \
  --set image.backend.pullPolicy=Never \
  --set image.frontend.pullPolicy=Never
```

### Using container registry credentials in Minikube

```bash
# Create a pull secret for private registries
kubectl create secret docker-registry ghcr-secret \
  --docker-server=ghcr.io \
  --docker-username=<username> \
  --docker-password=<personal-access-token> \
  --docker-email=<email>

# Reference in Helm values (add to values.yaml or --set)
helm install my-todo ./charts/todo-app-chart \
  --set imagePullSecrets[0].name=ghcr-secret
```

---

## Troubleshooting

### GitHub Actions: "Permission denied" on push
- Check settings → Actions → General → Workflow permissions
- Ensure "Read and write permissions" is enabled

### GitLab CI: "Authentication required" for registry
- GitLab CI automatically handles this; no manual setup needed
- If custom registries: add credentials in Settings → CI/CD → Variables

### Image not found after successful build
- Allow time for registry indexing (~10-30 seconds)
- Verify image tag: `docker pull <registry>/<image>:<tag>`
- Check workflow logs for actual tags produced

### Helm deployment fails with ImagePullBackOff
- Verify imagePullPolicy is correct (`IfNotPresent` or `Always`)
- Check registry credentials if private registry
- Use `minikube image load` if pulling from local registry

---

## Docker Hub Alternative Setup

To use Docker Hub instead of ghcr.io:

1. Create a Docker Hub personal access token at https://hub.docker.com/settings/security
2. Add GitHub secrets:
   - `DOCKERHUB_USERNAME`: your Docker Hub username
   - `DOCKERHUB_TOKEN`: your access token
3. Uncomment the Docker Hub login step in `.github/workflows/build-and-push.yml`
4. Update registry and image variables if needed

Example for Docker Hub:
```yaml
env:
  REGISTRY: docker.io
  BACKEND_IMAGE: myuser/todo-backend
  FRONTEND_IMAGE: myuser/todo-frontend
```

Then in Helm:
```bash
helm install my-todo ./charts/todo-app-chart \
  --set image.backend.repository=myuser/todo-backend \
  --set image.frontend.repository=myuser/todo-frontend
```

---

## Next Steps

1. Push code to main/develop branch or create a git tag
2. Watch workflow/pipeline execute (GitHub Actions → Actions tab, GitLab → CI/CD → Pipelines)
3. Verify images appear in registry
4. Deploy to Minikube or production cluster using Helm with registry images

---

## Reference

- GitHub Actions: https://docs.github.com/en/actions
- GitLab CI/CD: https://docs.gitlab.com/ee/ci/
- Docker Registry Guide: https://docs.docker.com/docker-hub/
- GitHub Container Registry: https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-container-registry
