// Perpindahan tampilan landing / masuk / daftar, dan buka-tutup aplikasi.
(function () {
  function setView(v) {
    var g = document.getElementById('gate');
    if (g) g.setAttribute('data-view', v);
    window.scrollTo(0, 0);
    var focusId = v === 'login' ? 'login_email' : v === 'register' ? 'reg_name' : null;
    if (focusId) setTimeout(function () { var el = document.getElementById(focusId); if (el) el.focus(); }, 60);
  }

  document.addEventListener('click', function (e) {
    var t = e.target.closest('[data-go]');
    if (!t) return;
    e.preventDefault();
    setView(t.getAttribute('data-go'));
  });

  // Tekan Enter di kolom kata sandi = tekan tombol kirim.
  document.addEventListener('keydown', function (e) {
    if (e.key !== 'Enter') return;
    var id = e.target && e.target.id;
    var map = { login_email: 'do_login', login_pw: 'do_login', reg_name: 'do_register', reg_email: 'do_register', reg_pw: 'do_register' };
    if (map[id]) {
      e.preventDefault();
      // Paksa Shiny mengirim isian sekarang juga (tanpa menunggu jeda debounce), baru tekan tombolnya.
      Object.keys(map).forEach(function (k) { var el = document.getElementById(k); if (el) $(el).trigger('change'); });
      var b = document.getElementById(map[id]); if (b) b.click();
    }
  });

  $(function () {
    Shiny.addCustomMessageHandler('authState', function (m) {
      document.body.classList.toggle('is-authed', !!m.on);
      if (!m.on) setView('landing'); else { window.scrollTo(0, 0); setTimeout(function () { window.dispatchEvent(new Event('resize')); }, 80); }
    });
    Shiny.addCustomMessageHandler('clearAuthForms', function (m) {
      ['login_pw', 'reg_pw'].forEach(function (id) { var el = document.getElementById(id); if (el) { el.value = ''; $(el).trigger('change'); } });
    });
  });
})();
