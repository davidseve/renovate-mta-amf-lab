# Document intake remediation lab

This monorepo contains a Java 21 document intake service in `app/`, Renovate and GitHub Actions workflows, and Helm charts for Migration Toolkit for Applications (MTA) on OpenShift on AWS. Renovate opens an approved dependency update PR. GitHub Actions sends its commit to Agentic Migration Factory (AMF), which publishes the remediation to the same PR.

Run `mvn -B -f app/pom.xml clean test` with JDK 21 and Maven 3.9 to check the application. The starting version of FileUpload is part of the exercise. Use synthetic data in an isolated lab.

## 1. Install MTA and AMF

Use an OpenShift cluster on AWS with a default RWO storage class and an HTTPS route reachable from GitHub-hosted runners. The lab was verified on OpenShift 4.22.25 with MTA 8.3.4, Agent Sandbox 1.0.1, and MiniMax M2 on Red Hat MaaS. Run these commands from the repository root with Bash, Git, GNU Make, `oc`, Helm, `gh`, `curl`, and `jq` installed. Log in with `oc` and confirm that it shows the expected API server before installing.

```bash
oc whoami --show-server
make install MAAS_BASE_URL="https://your-maas-endpoint" MAAS_KEY_FILE="/path/to/maas-key"
```

Set `MAAS_BASE_URL` to the endpoint without `/v1` and `MAAS_KEY_FILE` to a private file containing the API key without a trailing newline. The target reuses an existing `maas-credentials` Secret.

While `make install` waits, open the OpenShift console and approve only the initial plans for `mta-operator.v8.3.4` in `openshift-mta` and `agent-sandbox-operator.v1.0.1` in `agent-sandbox-system`. The target resumes once both operators are installed. It then waits for AMF, verifies the Gateway connection, and installs the persistent workflow. If the approval wait times out, finish the approvals and rerun the same command.

## 2. Connect the repository to MTA

Push this monorepo to GitHub with FileUpload `1.4` on `main`. In **Settings → Actions → General**, enable **Allow GitHub Actions to create and approve pull requests** and create an Environment named `aws`. Log in with `gh auth login` using an account that can configure this repository. Open the MTA route and change the initial Hub administrator password.

```bash
(umask 077; cp -n .env.example .env)
```

Fill in `APP_REPO` (`owner/repository`), `GITHUB_USER`, `GITHUB_SOURCE_PAT`, and `MTA_ADMIN_PASSWORD` in `.env`. Leave the other values at their defaults for this lab. Use a fine-grained GitHub PAT scoped to the monorepo with **Contents: Read and write** so AMF can push to the PR branch. Keep `.env` local. It is ignored by Git and uses Bash assignment syntax.

```bash
make configure
```

Using the active OpenShift context, this registers the repository and its Source Control credential in MTA, prepares the `github-actions-amf` service account, and configures the `aws` Environment. GitHub Actions gets the MTA application ID and a 30-day Hub token limited to submitting and reading workflow runs. The command creates the `netrc` files and the bootstrap Secret temporarily and removes them on exit. Rerun it to replace the token stored in GitHub when it expires.

## 3. Run the lab

1. In GitHub **Actions**, run **Renovate for the AMF Lab** on `main` with **Simulate the dependency update** unchecked.
2. Select FileUpload in the **Dependency Dashboard** issue and run Renovate again. It creates the PR and dispatches AMF automatically.
3. Open **Agentic → Workflow runs** in MTA and use the run name printed by the Action to follow the three stages. Review the commits and tests in the PR before merging.

The service source and Maven project come from [document-intake-service-amf-lab at `63e92ae`](https://github.com/davidseve/document-intake-service-amf-lab/tree/63e92ae71069b32391cf79ce4ddae297ca2ba696), based on the [document-intake-service template](https://github.com/lightwell-remediation/document-intake-service). The imported application retains its [Apache 2.0 license](app/LICENSE).
