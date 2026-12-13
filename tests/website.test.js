"use strict";

const assert = require("assert");
const fs = require("fs");
const path = require("path");

const WEBSITE_DIR = path.resolve(__dirname, "..", "website");

const REQUIRED_PAGES = [
  "index.html",
  "about.html",
  "courses.html",
  "faculty.html",
  "contact.html",
  "error.html"
];

const NAV_PAGES = [
  "index.html",
  "about.html",
  "courses.html",
  "faculty.html",
  "contact.html"
];

function runTests() {
  let passed = 0;

  // Test 1: Required HTML pages exist and are non-empty
  for (const page of REQUIRED_PAGES) {
    const filePath = path.join(WEBSITE_DIR, page);
    assert.ok(fs.existsSync(filePath), `Missing required page: ${page}`);
    const content = fs.readFileSync(filePath, "utf8");
    assert.ok(content.includes("<!DOCTYPE html>"), `${page} must declare HTML5 doctype`);
    assert.ok(content.includes("<title>"), `${page} must have a <title>`);
    assert.ok(content.includes("css/styles.css"), `${page} must reference css/styles.css`);
    passed += 1;
  }

  // Test 2: Main pages include responsive nav, footer, and main.js
  for (const page of NAV_PAGES) {
    const content = fs.readFileSync(path.join(WEBSITE_DIR, page), "utf8");
    assert.ok(content.includes("js/main.js"), `${page} must load js/main.js`);
    assert.ok(content.includes("<nav"), `${page} must contain <nav>`);
    assert.ok(content.includes("<footer"), `${page} must contain <footer>`);
    assert.ok(content.includes('id="site-version"'), `${page} must contain release version marker`);

    for (const target of NAV_PAGES) {
      assert.ok(content.includes(`href="${target}"`), `${page} is missing nav link to ${target}`);
    }
    passed += 1;
  }

  // Test 3: CSS and JS assets exist and contain no unresolved placeholders
  const cssPath = path.join(WEBSITE_DIR, "css", "styles.css");
  const jsPath = path.join(WEBSITE_DIR, "js", "main.js");
  assert.ok(fs.existsSync(cssPath), "Missing website/css/styles.css");
  assert.ok(fs.existsSync(jsPath), "Missing website/js/main.js");

  const cssContent = fs.readFileSync(cssPath, "utf8");
  const jsContent = fs.readFileSync(jsPath, "utf8");
  assert.ok(cssContent.includes("@media"), "styles.css must include responsive media queries");
  assert.ok(jsContent.includes("SITE_VERSION"), "main.js must define SITE_VERSION");
  assert.ok(!jsContent.includes("TODO"), "main.js must not contain unresolved TODO markers");
  passed += 1;

  // Test 4: Interactive elements exist on expected pages
  const coursesHtml = fs.readFileSync(path.join(WEBSITE_DIR, "courses.html"), "utf8");
  assert.ok(coursesHtml.includes("data-course-filter"), "courses.html must include track filter controls");

  const facultyHtml = fs.readFileSync(path.join(WEBSITE_DIR, "faculty.html"), "utf8");
  assert.ok(facultyHtml.includes('id="faculty-search"'), "faculty.html must include search input");

  const contactHtml = fs.readFileSync(path.join(WEBSITE_DIR, "contact.html"), "utf8");
  assert.ok(contactHtml.includes('id="contact-form"'), "contact.html must include inquiry form");
  passed += 1;

  console.log(`All ${passed} automated website test groups passed.`);
}

runTests();
