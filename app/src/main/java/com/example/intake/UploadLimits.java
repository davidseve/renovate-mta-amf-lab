package com.example.intake;

/**
 * Size limits applied to every upload.
 *
 * @param maxRequestBytes largest accepted request body
 * @param maxFileBytes largest accepted single document
 * @param maxFileCount largest accepted number of file parts in a single request
 */
public record UploadLimits(long maxRequestBytes, long maxFileBytes, long maxFileCount) {

  /** 50 MiB per request, 10 MiB per document, 100 files per request. */
  public static final UploadLimits DEFAULT = new UploadLimits(50L * 1024 * 1024, 10L * 1024 * 1024, 100L);
}
