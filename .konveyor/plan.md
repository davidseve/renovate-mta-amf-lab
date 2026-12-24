# Remediation Plan for GHSA-hfrx-6qgj-fp6c (CVE-2023-24998)

## Input SHAs
- source_sha: 11fc0728013f016acbf3b739b15df67db988b2a7
- baseline_sha: 6f889426743a5cbc1febcccc6208676b0d1342e8

## Source URL
- OSV Record: GHSA-hfrx-6qgj-fp6c
- Alias: CVE-2023-24998 - Apache Commons FileUpload denial of service vulnerability

## OSV Evidence Summary
The advisory states: "Apache Commons FileUpload before 1.5 does not limit the number of request parts to be processed resulting in the possibility of an attacker triggering a DoS with a malicious upload or series of uploads. Note that, like all of the file upload limits, the new configuration option (FileUploadBase#setFileCountMax) is **not enabled by default** and must be **explicitly configured**."

## Code Analysis
- **App Entry Point**: `com.example.intake.Application` (main class)
- **Upload Handler**: `DocumentsHandler.java` lines 28-39 - Initializes `FileUpload` with size limits
- **Current Protection**: 
  - `setSizeMax(limits.maxRequestBytes())` - total request size limit
  - `setFileSizeMax(limits.maxFileBytes())` - per-file size limit
- **Missing Protection**: `setFileCountMax()` - number of file parts limit (NOT configured)

## Defensive Change Required
Add explicit `setFileCountMax()` to `DocumentsHandler.java` to limit the number of file upload parts per request. This addresses the DoS vector where an attacker sends a request with an unlimited number of parts.

The limit should be set to a reasonable default (e.g., maximum expected number of documents per upload request, such as 10).

## Functional Test Criteria
- Verify the application compiles and unit tests pass: `mvn -B -f app/pom.xml clean test`
- Confirm `setFileCountMax` is invoked on the `FileUpload` instance during handler initialization

## Policy Decision Not Specified by Maintainer
The OSV advisory states that `setFileCountMax` "is not enabled by default and must be explicitly configured" - the application must decide what the appropriate file count limit should be. A reasonable default (e.g., 10) should be chosen by the application maintainer. The current code has no such limit configured, leaving the DoS vulnerability open even with the updated library version.