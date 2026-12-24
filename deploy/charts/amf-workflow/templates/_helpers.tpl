{{- define "amf-workflow.identity" -}}
name: {{ .Release.Name | quote }}
namespace: {{ .Release.Namespace | quote }}
{{- end -}}
