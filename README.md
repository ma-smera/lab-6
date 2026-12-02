# DevOps Lab 6: Jobs, CronJobs, ConfigMaps, Secrets and Helm

Tested on a local [kind](https://kind.sigs.k8s.io/) cluster (Kubernetes v1.37.0) with Helm v4.3.2.
The full report with screenshots is in [`Lab6_Report_Jobs_CronJobs_ConfigMaps_Secrets_Helm.docx`](Lab6_Report_Jobs_CronJobs_ConfigMaps_Secrets_Helm.docx).

| Folder | Contents |
|---|---|
| `cluster/` | kind cluster config (maps NodePort 30080 to localhost) |
| `jobs/` | `job.yaml` (3 completions, parallelism 2) and `cronjob.yaml` (every minute) |
| `config/` | ConfigMap, Secret and a Pod that uses both as env vars and mounted files |
| `helm/student-app/` | Helm chart: nginx Deployment + Service + ConfigMap + Secret |
| `helm/values-v2.yaml` | Override values used for `helm upgrade` |
| `scripts/` | `run-lab.ps1` runs every step and saves output; `render-shots.js` turns it into screenshots |
| `screenshots/` | Screenshots used in the report (`raw/` holds the captured terminal text) |

## Quick start

```powershell
kind create cluster --config cluster/kind-config.yaml

# Jobs and CronJobs
kubectl apply -f jobs/job.yaml
kubectl apply -f jobs/cronjob.yaml
kubectl get jobs,cronjobs

# ConfigMaps and Secrets
kubectl apply -f config/configmap.yaml -f config/secret.yaml
kubectl apply -f config/pod-config-demo.yaml
kubectl logs config-demo-pod

# Helm
helm install student-portal helm/student-app          # open http://localhost:30080
helm upgrade student-portal helm/student-app -f helm/values-v2.yaml
helm history student-portal
helm rollback student-portal 1
```

## Clean-up

```powershell
helm uninstall student-portal
kubectl delete -f jobs/ -f config/
kind delete cluster --name lab6
```

The Secret values in this repo (`admin` / `Lab6@Pass123`) are demo values for the lab only.
