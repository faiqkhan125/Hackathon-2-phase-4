{{- define "todo-app-chart.labels" -}}
app.kubernetes.io/name: {{ include "todo-app-chart.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "todo-app-chart.name" -}}
{{ .Chart.Name }}
{{- end }}

{{- define "todo-app-chart.fullname" -}}
{{ printf "%s-%s" .Release.Name .Chart.Name | trunc 63 | trimSuffix "-" }}
{{- end }}
