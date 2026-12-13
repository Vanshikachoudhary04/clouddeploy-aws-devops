"use strict";

const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const ROOT_DIR = path.resolve(__dirname, "..");
const SRC_DIR = path.join(ROOT_DIR, "website");
const DIST_DIR = path.join(ROOT_DIR, "dist");
const BIN_DIR = path.join(ROOT_DIR, "node_modules", ".bin");
const IS_WIN = process.platform === "win32";

function resolveBin(name) {
  return path.join(BIN_DIR, IS_WIN ? `${name}.cmd` : name);
}

function ensureDir(dirPath) {
  fs.mkdirSync(dirPath, { recursive: true });
}

function cleanDist() {
  fs.rmSync(DIST_DIR, { recursive: true, force: true });
  ensureDir(DIST_DIR);
  ensureDir(path.join(DIST_DIR, "css"));
  ensureDir(path.join(DIST_DIR, "js"));
}

function runMinifier(binName, args) {
  const binPath = resolveBin(binName);
  if (!fs.existsSync(binPath)) {
    throw new Error(`Missing build dependency "${binName}". Run "npm install" first.`);
  }
  execFileSync(binPath, args, {
    stdio: "inherit",
    shell: IS_WIN
  });
}

function buildHtml() {
  const htmlFiles = fs.readdirSync(SRC_DIR).filter((file) => file.endsWith(".html"));
  for (const file of htmlFiles) {
    const input = path.join(SRC_DIR, file);
    const output = path.join(DIST_DIR, file);
    runMinifier("html-minifier-terser", [
      "--collapse-whitespace",
      "--remove-comments",
      "--minify-css",
      "true",
      "--minify-js",
      "true",
      "-o",
      output,
      input
    ]);
  }
  return htmlFiles.length;
}

function buildCss() {
  const cssDir = path.join(SRC_DIR, "css");
  const cssFiles = fs.readdirSync(cssDir).filter((file) => file.endsWith(".css"));
  for (const file of cssFiles) {
    const input = path.join(cssDir, file);
    const output = path.join(DIST_DIR, "css", file);
    runMinifier("cleancss", ["-o", output, input]);
  }
  return cssFiles.length;
}

function buildJs() {
  const jsDir = path.join(SRC_DIR, "js");
  const jsFiles = fs.readdirSync(jsDir).filter((file) => file.endsWith(".js"));
  for (const file of jsFiles) {
    const input = path.join(jsDir, file);
    const output = path.join(DIST_DIR, "js", file);
    runMinifier("terser", [input, "--compress", "--mangle", "--output", output]);
  }
  return jsFiles.length;
}

function writeBuildMetadata() {
  const metadata = {
    project: "CloudDeploy",
    buildNumber: process.env.CODEBUILD_BUILD_NUMBER || "local",
    commitId: process.env.CODEBUILD_RESOLVED_SOURCE_VERSION || "local-dev",
    builtAtUtc: new Date().toISOString()
  };
  fs.writeFileSync(
    path.join(DIST_DIR, "build-metadata.json"),
    JSON.stringify(metadata, null, 2) + "\n",
    "utf8"
  );
}

function main() {
  console.log("Cleaning dist directory...");
  cleanDist();

  const htmlCount = buildHtml();
  const cssCount = buildCss();
  const jsCount = buildJs();
  writeBuildMetadata();

  console.log(
    `Build succeeded: minified ${htmlCount} HTML, ${cssCount} CSS, and ${jsCount} JS file(s) into dist/.`
  );
}

main();
