# Runs every Lab 6 step in order and saves the terminal output of each step
# to screenshots\raw\NN-name.txt (later rendered to PNG screenshots).
# Usage (from the repo root):  powershell -ExecutionPolicy Bypass -File scripts\run-lab.ps1
$ErrorActionPreference = 'Continue'
$env:Path = [Environment]::GetEnvironmentVariable('Path','User') + ';' + [Environment]::GetEnvironmentVariable('Path','Machine')
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
$raw = Join-Path $root 'screenshots\raw'
New-Item -ItemType Directory -Force $raw | Out-Null

function Step([string]$name, [string[]]$cmds) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($c in $cmds) {
        [void]$sb.AppendLine("PS D:\SEM5\Devops\CIA-3\lab-6> $c")
        $out = Invoke-Expression "$c 2>&1" | Out-String -Width 220
        [void]$sb.Append($out.TrimEnd() + "`n")
        [void]$sb.AppendLine("")
    }
    [void]$sb.Append("PS D:\SEM5\Devops\CIA-3\lab-6> ")
    [IO.File]::WriteAllText((Join-Path $raw "$name.txt"), $sb.ToString(), (New-Object Text.UTF8Encoding $false))
    Write-Host "captured $name"
}

# ---- reset objects so each step is shown from scratch (CronJob keeps running for history) ----
kubectl delete job report-job manual-backup --ignore-not-found 2>&1 | Out-Null
kubectl delete pod config-demo-pod --ignore-not-found --grace-period=0 --force 2>&1 | Out-Null
kubectl delete configmap app-config cli-config --ignore-not-found 2>&1 | Out-Null
kubectl delete secret db-secret api-secret --ignore-not-found 2>&1 | Out-Null
helm uninstall student-portal 2>&1 | Out-Null
Start-Sleep 5

# ---------------- Part 0: cluster ----------------
Step '01-cluster' @(
  'kind get clusters',
  'kubectl cluster-info',
  'kubectl get nodes -o wide'
)

# ---------------- Part 1: Jobs ----------------
Step '02-job-apply' @(
  'kubectl apply -f jobs/job.yaml',
  'Start-Sleep 6; kubectl get jobs report-job',
  'kubectl get pods -l task=batch'
)
kubectl wait --for=condition=complete job/report-job --timeout=180s | Out-Null
Step '03-job-complete' @(
  'kubectl get jobs report-job',
  'kubectl get pods -l task=batch -o wide',
  'kubectl logs -l task=batch --prefix --tail=20'
)
Step '04-job-describe' @(
  'kubectl describe job report-job'
)

# ---------------- Part 2: CronJobs ----------------
Step '05-cronjob' @(
  'kubectl apply -f jobs/cronjob.yaml',
  'kubectl get cronjob backup-cronjob -o wide',
  'kubectl get jobs --sort-by=.metadata.creationTimestamp',
  'kubectl get pods -l task=scheduled'
)
$last = (kubectl get pods -l task=scheduled --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1:].metadata.name}')
Step '06-cronjob-logs' @(
  "kubectl logs $last",
  'kubectl describe cronjob backup-cronjob | Select-Object -Last 12'
)
Step '07-cronjob-manual' @(
  'kubectl create job manual-backup --from=cronjob/backup-cronjob',
  'kubectl wait --for=condition=complete job/manual-backup --timeout=60s',
  'kubectl logs job/manual-backup',
  'kubectl patch cronjob backup-cronjob -p ''{\"spec\":{\"suspend\":true}}''',
  'kubectl get cronjob backup-cronjob',
  'kubectl patch cronjob backup-cronjob -p ''{\"spec\":{\"suspend\":false}}''',
  'kubectl get cronjob backup-cronjob'
)

# ---------------- Part 3: ConfigMaps & Secrets ----------------
Step '08-configmap' @(
  'kubectl apply -f config/configmap.yaml',
  'kubectl create configmap cli-config --from-literal=COLOR=blue --from-literal=REGION=ap-south-1',
  'kubectl get configmaps',
  'kubectl describe configmap app-config'
)
Step '09-secret' @(
  'kubectl apply -f config/secret.yaml',
  'kubectl create secret generic api-secret --from-literal=API_KEY=demo-key-12345',
  'kubectl get secrets',
  'kubectl describe secret db-secret',
  'kubectl get secret db-secret -o jsonpath=''{.data.DB_PASSWORD}''',
  '[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String((kubectl get secret db-secret -o jsonpath=''{.data.DB_PASSWORD}'')))'
)
kubectl apply -f config/pod-config-demo.yaml | Out-Null
kubectl wait --for=condition=Ready pod/config-demo-pod --timeout=120s | Out-Null
Step '10-pod-config' @(
  'kubectl get pod config-demo-pod',
  'kubectl logs config-demo-pod'
)
Step '11-pod-exec' @(
  'kubectl exec config-demo-pod -- sh -c "env | grep -E ''APP_|DB_|MAX_'' | sort"',
  'kubectl exec config-demo-pod -- ls -l /etc/config /etc/secret',
  'kubectl exec config-demo-pod -- cat /etc/config/app.properties'
)

# ---------------- Part 4: Helm ----------------
Step '12-helm-chart' @(
  'helm version --short',
  'Get-ChildItem -Recurse -File helm/student-app | ForEach-Object { $_.FullName.Replace((Get-Location).Path + ''\'', '''') }',
  'helm lint helm/student-app'
)
Step '13-helm-template' @(
  'helm template student-portal helm/student-app --show-only templates/service.yaml',
  'helm install student-portal helm/student-app --dry-run=client | Select-Object -First 12'
)
Step '14-helm-install' @(
  'helm install student-portal helm/student-app'
)
kubectl rollout status deployment/student-portal-student-app --timeout=120s | Out-Null
Step '15-helm-resources' @(
  'helm list',
  'kubectl get all -l app.kubernetes.io/instance=student-portal',
  'kubectl get configmap,secret -l app.kubernetes.io/instance=student-portal',
  '(Invoke-WebRequest http://localhost:30080 -UseBasicParsing).StatusCode'
)
& "$PSScriptRoot\browser-shot.ps1" -Name '16-app-v1'

Step '17-helm-upgrade' @(
  'Get-Content helm/values-v2.yaml',
  'helm upgrade student-portal helm/student-app -f helm/values-v2.yaml',
  'kubectl rollout status deployment/student-portal-student-app --timeout=120s',
  'kubectl get pods -l app.kubernetes.io/instance=student-portal'
)
& "$PSScriptRoot\browser-shot.ps1" -Name '18-app-v2'

Step '19-helm-rollback' @(
  'helm history student-portal',
  'helm rollback student-portal 1',
  'kubectl rollout status deployment/student-portal-student-app --timeout=120s',
  'helm history student-portal',
  'kubectl get pods -l app.kubernetes.io/instance=student-portal'
)
& "$PSScriptRoot\browser-shot.ps1" -Name '20-app-rollback'

Step '21-summary' @(
  'kubectl get cronjobs,jobs,configmaps,secrets,deployments,services'
)
Write-Host 'Lab run complete.'
