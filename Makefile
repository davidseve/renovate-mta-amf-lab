SHELL := /bin/bash

.PHONY: check install configure

check:
	@test "$$(cat CLAUDE.md)" = '@AGENTS.md'
	@bash -n scripts/register-mta-application.sh
	@bash -n scripts/configure-amf.sh
	@bash -n .env.example
	@jq -e . renovate.json >/dev/null
	@helm lint deploy/charts/mta-amf -f deploy/charts/mta-amf/values-aws.yaml --set-string gateway.endpoint=https://maas.example.com
	@helm lint deploy/charts/amf-workflow -f deploy/charts/amf-workflow/values-persistent.yaml

configure:
	@bash scripts/configure-amf.sh

install:
	@set -euo pipefail; \
	: "$${MAAS_BASE_URL:?Set MAAS_BASE_URL to the MaaS endpoint without /v1}"; \
	ns=openshift-mta; \
	platform=deploy/charts/mta-amf; \
	workflow=deploy/charts/amf-workflow; \
	oc whoami --show-server; \
	release=$$(helm list -n "$$ns" --short --filter '^mta-amf$$'); \
	if [[ -z "$$release" ]]; then \
	  helm upgrade --install mta-amf "$$platform" -n "$$ns" --create-namespace; \
	fi; \
	printf '%s\n' 'If approval is pending, approve only these InstallPlans in OpenShift:' \
	  '  openshift-mta: mta-operator.v8.3.4' \
	  '  agent-sandbox-system: agent-sandbox-operator.v1.0.1'; \
	for csv in "$$ns/mta-operator.v8.3.4" agent-sandbox-system/agent-sandbox-operator.v1.0.1; do \
	  oc -n "$${csv%/*}" wait "csv/$${csv#*/}" --for=create --timeout=10m; \
	  oc -n "$${csv%/*}" wait "csv/$${csv#*/}" --for=jsonpath='{.status.phase}'=Succeeded --timeout=5m; \
	done; \
	secret=$$(oc -n "$$ns" get secret maas-credentials --ignore-not-found -o name); \
	if [[ -z "$$secret" ]]; then \
	  : "$${MAAS_KEY_FILE:?Set MAAS_KEY_FILE to the private file containing the API key}"; \
	  test -s "$$MAAS_KEY_FILE" && test -r "$$MAAS_KEY_FILE" || { printf '%s\n' 'MAAS_KEY_FILE must be a readable, nonempty file.' >&2; exit 1; }; \
	  oc -n "$$ns" create secret generic maas-credentials --from-file="api-key=$$MAAS_KEY_FILE"; \
	fi; \
	tackle=$$(oc -n "$$ns" get tackle mta --ignore-not-found -o name); \
	if [[ -z "$$tackle" ]]; then \
	  helm upgrade mta-amf "$$platform" -n "$$ns" -f "$$platform/values-aws.yaml" --set gateway.enabled=false; \
	fi; \
	oc -n "$$ns" wait tackle/mta --for=condition=AgenticControllerReady --timeout=420s; \
	helm upgrade mta-amf "$$platform" -n "$$ns" -f "$$platform/values-aws.yaml" \
	  --set-string "gateway.endpoint=$$MAAS_BASE_URL"; \
	oc -n "$$ns" wait gateway.konveyor.io/maas-minimax-m2 --for=jsonpath='{.status.connectionVerified}'=true --timeout=300s; \
	helm upgrade --install amf-remediation "$$workflow" -n "$$ns" -f "$$workflow/values-persistent.yaml"; \
	oc -n "$$ns" wait agentworkflow/amf-remediation --for=condition=Ready --timeout=120s
