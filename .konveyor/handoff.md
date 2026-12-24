# Remediation Handoff for GHSA-hfrx-6qgj-fp6c (CVE-2023-24998)

## Summary
Applied defensive remediation for Apache Commons FileUpload denial of service vulnerability (CVE-2023-24998). The fix adds explicit file count limit protection to prevent DoS attacks via excessive file parts.

## Changes Made

### 1. UploadLimits.java
- Added `maxFileCount` field to the record (third parameter)
- Updated `DEFAULT` constant to include 100 files per request limit
- Documented the new parameter in JavaDoc

### 2. DocumentsHandler.java
- Added import for `FileCountLimitExceededException`
- Added call to `upload.setFileCountMax(limits.maxFileCount())` in constructor
- Updated catch block to handle `FileCountLimitExceededException` (returns HTTP 413)

### 3. IntakeServerTest.java
- Updated test setup to use 3-argument UploadLimits (fileCountMax=10)
- Added regression test `rejectsMoreFilesThanFileCountLimit()` that verifies the protection works correctly

## Test Results
All 13 tests pass:
- 4 DocumentStoreTest tests
- 9 IntakeServerTest tests (including new file count limit test)

## Application Policy Assumption
The default limit of 100 files per request is conservative and should accommodate normal use cases. Applications requiring more files per request can configure a higher limit via `UploadLimits`.

## How Protection is Active
`DocumentsHandler` is the entry point for all multipart uploads at `POST /documents`. With the fix applied, `setFileCountMax()` is called during handler initialization, protecting every incoming request against excessive file part DoS attacks.