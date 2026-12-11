// Shared by every page: fills in addresses, copy buttons, and the
// "Am I protected?" check.
(function () {
  const S = window.SITE || {};
  const values = {
    name: S.name,
    domain: S.domain,
    dnsHost: "dns." + S.domain,
    ipv4: S.ipv4,
    ipv6: S.ipv6,
    backupIpv4: S.backupIpv4,
    backupIpv6: S.backupIpv6,
    profileUrl: "/profile/family-dns.mobileconfig",
  };

  document.querySelectorAll("[data-fill]").forEach((el) => {
    const v = values[el.dataset.fill];
    if (v) el.textContent = v;
  });
  document.querySelectorAll("[data-href]").forEach((el) => {
    const v = values[el.dataset.href];
    if (v) el.setAttribute("href", v);
  });
  // Pages that mention IPv6 hide those parts when the server has none.
  if (!S.ipv6) document.querySelectorAll("[data-if-ipv6]").forEach((el) => el.classList.add("hidden"));

  document.querySelectorAll(".copy").forEach((box) => {
    const btn = box.querySelector("button");
    const code = box.querySelector("code");
    if (!btn || !code) return;
    btn.addEventListener("click", async () => {
      try {
        await navigator.clipboard.writeText(code.textContent.trim());
      } catch (e) {
        const r = document.createRange();
        r.selectNodeContents(code);
        const sel = getSelection();
        sel.removeAllRanges();
        sel.addRange(r);
        document.execCommand("copy");
      }
      const old = btn.textContent;
      btn.textContent = "কপি হয়েছে ✓";
      setTimeout(() => (btn.textContent = old), 2000);
    });
  });

  // check.<domain> exists only inside our resolver. If this device can load
  // it, its DNS goes through us; anywhere else the name does not exist.
  async function isProtected() {
    const ctrl = new AbortController();
    const t = setTimeout(() => ctrl.abort(), 6000);
    try {
      const r = await fetch("https://check." + S.domain + "/?t=" + Date.now(), {
        cache: "no-store",
        signal: ctrl.signal,
      });
      const j = await r.json();
      return j.protected === true;
    } catch (e) {
      return false;
    } finally {
      clearTimeout(t);
    }
  }

  const box = document.getElementById("status");
  const btn = document.getElementById("check");
  if (box && btn) {
    const run = async () => {
      box.className = "status wait";
      box.innerHTML = "দেখছি…";
      const ok = await isProtected();
      if (ok) {
        box.className = "status ok";
        box.innerHTML =
          "✓ এই ডিভাইস সুরক্ষিত।" +
          "<p>খারাপ ও জুয়ার সাইট এখন এই ফোন বা কম্পিউটারে খুলবে না। বাড়ির অন্য ফোনগুলোতেও একই বোতাম চেপে দেখুন।</p>";
      } else {
        box.className = "status bad";
        box.innerHTML =
          "✗ এই ডিভাইস এখনো সুরক্ষিত নয়।" +
          "<p>নিচে আপনার ডিভাইস বেছে নিয়ে চালু করুন। চালু করার পর আবার এই বোতাম চাপুন। সদ্য চালু করে থাকলে ১–২ মিনিট অপেক্ষা করে আবার চেষ্টা করুন।</p>";
      }
    };
    btn.addEventListener("click", run);
    if (btn.dataset.auto !== undefined) run();
  }
})();
