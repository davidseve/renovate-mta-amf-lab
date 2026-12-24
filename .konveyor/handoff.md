# Remediation Handoff for GHSA-hfrx-6qgj-fp6c

## Summary

Applied defensive fix for CVE-2023-24998 (Apache Commons FileUpload denial of service vulnerability).

## Changes Made

### 1. UploadLimits.java
- Added `maxFileCount` parameter to the record to specify the maximum number of file parts per request
- Updated the default limit to 100 files per request

### 2. DocumentsHandler.java
- Added `setFileCountMax(limits.maxFileCount())` to configure the file count limit on the FileUpload instance
- Added handling for `FileCountLimitExceededException` to return HTTP 413 when the limit is exceeded

### 3. IntakeServerTest.java
- Updated test to use 3-parameter constructor (added `maxFileCount` of 10)
- Added new test `rejectsMoreDocumentsThanAllowed()` that verifies the file count limit enforcement with a low limit (2 files)

## Test Results

```
Tests run: 13, Failures: 0, Errors: 0, Skipped: 0
BUILD SUCCESS
```

## Application Policy Decision

The application uses a default file count limit of 100, which is a reasonable upper bound for typical document intake workflows. This limit:
- Prevents DoS attacks via unlimited file part uploads
- Is not enabled by default in the library, so explicit configuration is required (as recommended by the advisory)
- Can be customized via the `UploadLimits` record for different deployment scenarios

## Regression Test

The new test `rejectsMoreDocumentsThanAllowed()` uses a very low limit (2 files) to verify the mitigation is active on the normal runtime path. It would fail if the file count limit were removed or disabled, confirming the defensive mechanism is enforced.