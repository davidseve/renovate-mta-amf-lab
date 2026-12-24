{{- define "mta-amf.subscriptionSpec" -}}
name: {{ .package }}
channel: {{ .operator.channel | quote }}
source: {{ .catalog.name | quote }}
sourceNamespace: {{ .catalog.namespace | quote }}
startingCSV: {{ .operator.startingCSV | quote }}
installPlanApproval: {{ .operator.installPlanApproval | quote }}
{{- end -}}
