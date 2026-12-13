(function () {
  "use strict";

  const SITE_VERSION = "v1.0.0";

  // 1. Mobile Navigation Toggle
  const navToggle = document.getElementById("nav-toggle");
  const navLinks = document.getElementById("nav-links");

  if (navToggle && navLinks) {
    navToggle.addEventListener("click", function () {
      const isOpen = navLinks.classList.toggle("open");
      navToggle.setAttribute("aria-expanded", String(isOpen));
    });
  }

  // 2. Dynamic Copyright Year & Version Badge
  const yearEl = document.getElementById("current-year");
  if (yearEl) {
    yearEl.textContent = String(new Date().getFullYear());
  }

  const versionEl = document.getElementById("site-version");
  if (versionEl) {
    versionEl.textContent = SITE_VERSION;
  }

  // 3. Course Track Filter (courses.html)
  const courseButtons = document.querySelectorAll("[data-course-filter]");
  const courseCards = document.querySelectorAll("[data-course-track]");

  if (courseButtons.length > 0 && courseCards.length > 0) {
    courseButtons.forEach(function (button) {
      button.addEventListener("click", function () {
        const selected = button.getAttribute("data-course-filter");

        courseButtons.forEach(function (btn) {
          btn.classList.remove("active");
        });
        button.classList.add("active");

        courseCards.forEach(function (card) {
          const track = card.getAttribute("data-course-track");
          if (selected === "all" || track === selected) {
            card.classList.remove("hidden");
          } else {
            card.classList.add("hidden");
          }
        });
      });
    });
  }

  // 4. Faculty Search & Specialization Filter (faculty.html)
  const facultySearch = document.getElementById("faculty-search");
  const facultyButtons = document.querySelectorAll("[data-faculty-filter]");
  const facultyCards = document.querySelectorAll("[data-faculty-area]");
  const facultyEmpty = document.getElementById("faculty-empty");

  let activeArea = "all";

  function applyFacultyFilter() {
    if (facultyCards.length === 0) return;

    const query = facultySearch ? facultySearch.value.trim().toLowerCase() : "";
    let visibleCount = 0;

    facultyCards.forEach(function (card) {
      const area = card.getAttribute("data-faculty-area") || "";
      const text = card.textContent.toLowerCase();
      const matchesArea = activeArea === "all" || area === activeArea;
      const matchesQuery = query === "" || text.includes(query);

      if (matchesArea && matchesQuery) {
        card.classList.remove("hidden");
        visibleCount += 1;
      } else {
        card.classList.add("hidden");
      }
    });

    if (facultyEmpty) {
      facultyEmpty.classList.toggle("hidden", visibleCount > 0);
    }
  }

  if (facultyButtons.length > 0) {
    facultyButtons.forEach(function (button) {
      button.addEventListener("click", function () {
        activeArea = button.getAttribute("data-faculty-filter") || "all";
        facultyButtons.forEach(function (btn) {
          btn.classList.remove("active");
        });
        button.classList.add("active");
        applyFacultyFilter();
      });
    });
  }

  if (facultySearch) {
    facultySearch.addEventListener("input", applyFacultyFilter);
  }

  // 5. Contact Form Validation & Static Confirmation (contact.html)
  const contactForm = document.getElementById("contact-form");
  const formFeedback = document.getElementById("form-feedback");

  if (contactForm && formFeedback) {
    contactForm.addEventListener("submit", function (event) {
      event.preventDefault();

      const name = document.getElementById("full-name").value.trim();
      const email = document.getElementById("email").value.trim();
      const topic = document.getElementById("topic").value.trim();
      const message = document.getElementById("message").value.trim();

      const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

      formFeedback.className = "form-feedback";

      if (name.length < 2) {
        formFeedback.textContent = "Please enter your full name (at least 2 characters).";
        formFeedback.classList.add("error");
        return;
      }

      if (!emailPattern.test(email)) {
        formFeedback.textContent = "Please enter a valid email address.";
        formFeedback.classList.add("error");
        return;
      }

      if (message.length < 10) {
        formFeedback.textContent = "Please enter a message of at least 10 characters.";
        formFeedback.classList.add("error");
        return;
      }

      formFeedback.textContent =
        "Thank you, " +
        name +
        ". Your inquiry regarding \"" +
        topic +
        "\" has been recorded for the IT Department office.";
      formFeedback.classList.add("success");
      contactForm.reset();
    });
  }
})();
