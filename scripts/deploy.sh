#!/usr/bin/env bash
set -euo pipefail

# Deploys built static assets (dist/) to a target S3 bucket
# and invalidates the corresponding CloudFront distribution if enabled.

ENVIRONMENT="${TARGET_ENV:?TARGET_ENV must be set (staging or production)}"
BUCKET_NAME="${TARGET_BUCKET:-}"
DIST_ID="${DISTRIBUTION_ID:-}"
SSM_PREFIX="${SSM_PARAM_PREFIX:-/itcloud/${ENVIRONMENT}}"
ARTIFACTS_DIR="${CODEBUILD_SRC_DIR_BuildArtifact:-dist}"

if [ -z "${BUCKET_NAME}" ]; then
  BUCKET_NAME="$(aws ssm get-parameter --name "${SSM_PREFIX}/s3_bucket_name" --query "Parameter.Value" --output text)"
fi

if [ -z "${DIST_ID}" ]; then
  DIST_ID="$(aws ssm get-parameter --name "${SSM_PREFIX}/cloudfront_distribution_id" --query "Parameter.Value" --output text)"
fi

if [ ! -d "${ARTIFACTS_DIR}" ] || [ ! -f "${ARTIFACTS_DIR}/index.html" ]; then
  echo "ERROR: ${ARTIFACTS_DIR}/index.html not found. Build artifact is incomplete."
  exit 1
fi

echo "=========================================="
echo "Deploying Environment : ${ENVIRONMENT}"
echo "Artifacts Directory   : ${ARTIFACTS_DIR}"
echo "Target S3 Bucket      : ${BUCKET_NAME}"
echo "CloudFront Dist ID    : ${DIST_ID}"
echo "=========================================="

# Sync static assets (CSS/JS/JSON) with 1-day cache
aws s3 sync "${ARTIFACTS_DIR}/" "s3://${BUCKET_NAME}/" \
  --delete \
  --exclude "*.html" \
  --exclude "build-metadata.json" \
  --cache-control "public, max-age=86400"

# Sync HTML and build metadata with no-cache so updates show immediately
aws s3 sync "${ARTIFACTS_DIR}/" "s3://${BUCKET_NAME}/" \
  --exclude "*" \
  --include "*.html" \
  --include "build-metadata.json" \
  --cache-control "no-cache, no-store, must-revalidate"

if [ -n "${DIST_ID}" ] && [ "${DIST_ID}" != "NONE" ]; then
  echo "Creating CloudFront invalidation for distribution ${DIST_ID}..."
  INVALIDATION_ID="$(aws cloudfront create-invalidation \
    --distribution-id "${DIST_ID}" \
    --paths "/*" \
    --query "Invalidation.Id" \
    --output text)"

  echo "Invalidation submitted: ${INVALIDATION_ID}"
  echo "Waiting for CloudFront invalidation to complete..."
  aws cloudfront wait invalidation-completed \
    --distribution-id "${DIST_ID}" \
    --id "${INVALIDATION_ID}"
else
  echo "CloudFront invalidation skipped (S3 static website fallback mode active)."
fi

echo "Deployment to ${ENVIRONMENT} completed successfully."
