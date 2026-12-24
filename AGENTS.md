# AGENTS.md

This repository contains a Java document intake service and an end-to-end remediation lab. Renovate opens an update PR, GitHub Actions submits its commit to MTA Hub, and AMF publishes its changes to that PR.

- Keep the single-module Maven application and its license in `app/`, with code and tests under `app/src/`. Use Java 21 and `mvn -B -f app/pom.xml clean test`.
- Keep FileUpload `1.4` on the demo baseline. Renovate proposes the update to `1.5` after Dashboard approval.
- Use `make install` to install the Helm charts in `deploy/` on OpenShift. Keep initial Operator Lifecycle Manager (OLM) approvals manual. The GitHub Actions workflows at `.github/workflows/` use the `aws` environment to submit individual runs.
- Use `make configure` with a private `.env` to register the application in MTA and configure the GitHub Environment. Keep only defaults and empty credential fields in `.env.example`.
- Confirm the target context and namespace before making cluster changes. Use an isolated test cluster and only synthetic application data.
- Keep secrets out of Git, Helm values, logs, and workflow outputs. Use credentials scoped to their respective cluster, repository, or service.
- Get explicit approval before pushing changes or publishing the repository.
- Write public code, messages, documentation, commit messages, and AMF artifacts in English. Keep private evaluation notes in the ignored `docs/` directory.
- Run `make check` after configuration changes. See [README.md](README.md) for the setup and the demo procedure.
