"use strict";

const fs = require("fs");
const path = require("path");

const ROOT_DIR = path.resolve(__dirname, "..");

const SKIP_DIRS = new Set([
  ".git",
  ".terraform",
  "node_modules",
  "dist",
  "build"
]);

const SKIP_FILES = new Set([
  "secret-scan.js"
]);

const SECRET_PATTERNS = [
  { name: "AWS Access Key ID", regex: /\b(A3T[A-Z0-9]|AKIA|ASIA)[A-Z0-9]{16}\b/g },
  { name: "AWS Secret Access Key assignment", regex: /aws_secret_access_key\s*[:=]\s*["']?[A-Za-z0-9/+=]{30,}["']?/gi },
  { name: "Private Key Block", regex: /-----BEGIN (RSA |EC |DSA |OPENSSH )?PRIVATE KEY-----/g },
  { name: "GitHub Personal Access Token", regex: /\bgh[pousr]_[A-Za-z0-9_]{36,}\b/g },
  { name: "Hardcoded Password Assignment", regex: /\b(password|passwd|api_secret)\s*[:=]\s*["'][^"']{8,}["']/gi }
];

function walk(dir, collected = []) {
  const entries = fs.readdirSync(dir, { withFileTypes: true });
  for (const entry of entries) {
    if (SKIP_DIRS.has(entry.name)) continue;
    const fullPath = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      walk(fullPath, collected);
    } else if (entry.isFile() && !SKIP_FILES.has(entry.name)) {
      collected.push(fullPath);
    }
  }
  return collected;
}

function scanFile(filePath) {
  const findings = [];
  const content = fs.readFileSync(filePath, "utf8");
  const lines = content.split(/\r?\n/);

  lines.forEach((line, index) => {
    for (const pattern of SECRET_PATTERNS) {
      pattern.regex.lastIndex = 0;
      if (pattern.regex.test(line)) {
        findings.push({
          file: path.relative(ROOT_DIR, filePath),
          line: index + 1,
          rule: pattern.name
        });
      }
    }
  });

  return findings;
}

function main() {
  const files = walk(ROOT_DIR);
  const allFindings = [];

  for (const file of files) {
    allFindings.push(...scanFile(file));
  }

  if (allFindings.length > 0) {
    console.error("SECRET SCAN FAILED! Potential secrets detected:");
    for (const item of allFindings) {
      console.error(`  - ${item.file}:${item.line} [${item.rule}]`);
    }
    process.exit(1);
  }

  console.log(`Secret scan passed (${files.length} files scanned, 0 findings).`);
}

main();
