# Remediation Plan for GHSA-hfrx-6qgj-fp6c (CVE-2023-24998)

## Input SHAs
- **HEAD (baseline):** b81fd67b7897a470a9f9fc4cd94af8ba0f61f60b
- **origin/main (source):** 11fc0728013f016acbf3b739b15df67db988b2a7

## Vulnerability Summary
Apache Commons FileUpload before 1.5 does not limit the number of request parts to be processed, allowing attackers to trigger a DoS with malicious uploads. The fix adds `FileUploadBase#setFileCountMax()` which must be explicitly configured.

## Affected Package in This Application
- **Package:** `commons-fileupload:commons-fileupload`
- **Vulnerable version:** 1.4 (per advisory, affected up to but not including 1.5)
- **Fixed version:** 1.5

## Current Application State
- **pom.xml:** Already uses `commons-fileupload:commons-fileupload:1.5`
- **UploadLimits:** Defines only `maxRequestBytes` and `maxFileBytes` - **no file count limit**

## Relevant Code
1. `app/pom.xml` - Line 25: `<commons-fileupload.version>1.5</commons-fileupload.version>`
2. `app/src/main/java/com/example/intake/DocumentsHandler.java`:
   - Lines 28-31: Creates `FileUpload` and configures `setSizeMax()` and `setFileSizeMax()`
   - **Missing:** No call to `setFileCountMax()` to limit number of parts

## Defensive Change Required
Add `fileCountMax` to the `UploadLimits` record and configure it in `DocumentsHandler`:

1. Add `maxFileCount` field to `UploadLimits.java` with a reasonable default (e.g., 100)
2. In `DocumentsHandler.java`, call `upload.setFileCountMax(limits.maxFileCount())`

## Policy Decision Not Specified by Maintainer
The advisory states: *"Note that, like all of the file upload limits, the new configuration option (FileUploadBase#setFileCountMax) is not enabled by default and must be explicitly configured."*

The maintainer has **not specified** what the default file count limit should be. This is a policy decision left to the application operator. The plan uses a conservative default of 100 files per request.

## Functional Test Criteria
- All existing tests pass (`mvn -B -f app/pom.xml clean test`)
- The application should reject multipart requests exceeding the file count limit (though no explicit test is required to be added)

## How Protection is Active
The `DocumentsHandler` is the entry point for all multipart uploads at `POST /documents`. It is created by `IntakeServer.start()` and configured with the `UploadLimits`. With the fix applied, `setFileCountMax()` will be called during handler initialization, protecting every incoming request.