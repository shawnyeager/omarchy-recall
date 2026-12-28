// Pure deterministic timeline & spring-physics engine for the Omarchy Recall launch film.
// Every visual property (camera push-in/pull-out on completed actions, floating editorial
// super-titles, frosted 3D hardware keycaps, blur-through transition, and closing lockup)
// is a pure function of time `t` (seconds) + `beats.json`.

export function clamp(v, lo, hi) {
  return v < lo ? lo : v > hi ? hi : v;
}

export function lerp(a, b, u) {
  return a + (b - a) * u;
}

export function easeOutCubic(u) {
  const x = clamp(u, 0, 1);
  return 1 - Math.pow(1 - x, 3);
}

export function easeInOutCubic(u) {
  const x = clamp(u, 0, 1);
  return x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2;
}

export function easeOutQuint(u) {
  const x = clamp(u, 0, 1);
  return 1 - Math.pow(1 - x, 5);
}

export function spring(t, t0, { stiffness = 170, damping = 22 } = {}) {
  const dt = t - t0;
  if (dt <= 0) return 0;
  const w0 = Math.sqrt(stiffness);
  const zeta = damping / (2 * w0);
  if (zeta < 1) {
    const wd = w0 * Math.sqrt(1 - zeta * zeta);
    return 1 - Math.exp(-zeta * w0 * dt) * (Math.cos(wd * dt) + (zeta * w0 / wd) * Math.sin(wd * dt));
  }
  return 1 - Math.exp(-w0 * dt) * (1 + w0 * dt);
}

export function sampleTrack(keys, t) {
  if (!keys.length) return 0;
  if (t <= keys[0].t) return keys[0].value;
  for (let i = 0; i < keys.length - 1; i++) {
    const a = keys[i];
    const b = keys[i + 1];
    if (t <= b.t) {
      const span = Math.max(1e-6, b.t - a.t);
      const u = (t - a.t) / span;
      const e = b.ease === "quint" ? easeOutQuint(u) : easeInOutCubic(u);
      return lerp(a.value, b.value, e);
    }
  }
  return keys[keys.length - 1].value;
}

export function buildPlan(beats) {
  const rawEvents = beats.events || {};
  const trimStart = Number(rawEvents.desktop_open || 0);
  const e = {};
  for (const [k, v] of Object.entries(rawEvents)) {
    e[k] = Math.max(0, Number((Number(v) - trimStart).toFixed(3)));
  }

  const endFootage = Math.max(1.0, Number(((beats.duration || rawEvents.footage_end || 24.0) - trimStart).toFixed(3)));
  const summon = e.summon_recall ?? 1.10;
  const jumpLive = e.action_jump_live ?? 3.6;
  const summon2 = e.summon_2 ?? 5.0;
  const stripe = e.type_stripe ?? 5.4;
  const sql = e.quicklook_sql ?? 7.4;
  const openFilesMenu = e.open_files_menu ?? 8.3;
  const openFolio = e.action_open_folio ?? 9.5;
  const summon3 = e.summon_3 ?? 11.2;
  const fil = e.type_fil ?? 11.6;
  const tab = e.press_tab ?? 12.3;
  const openPlain = e.action_open_plain ?? 14.3;
  const summon4 = e.summon_4 ?? 16.3;
  const scopes = e.open_scopes ?? 16.7;
  const opencode = e.select_opencode ?? 18.7;
  const actions = e.open_actions ?? 20.1;
  const openTerm = e.action_open_terminal ?? 22.1;

  const outroStart = Math.max(endFootage - 0.16, openTerm + 1.25);
  const outroDuration = 3.55;
  const totalDuration = Number((outroStart + outroDuration).toFixed(3));

  // Push in gracefully when Recall is open; pull smoothly back to 1.0x when each real OS
  // action completes (Hyprland WS2 jump, Omarchy Folio, Omarchy Plain, and foot terminal)
  // so viewers see the complete desktop result with full top bar & workspace feedback!
  const camScale = [
    { t: 0.0, value: 1.0 },
    { t: Math.max(0.1, summon - 0.05), value: 1.015 },
    { t: summon + 0.52, value: 1.10, ease: "quint" },
    { t: jumpLive - 0.04, value: 1.11 },
    { t: jumpLive + 0.40, value: 1.0, ease: "quint" },       // Pull wide for live WS2 Claude pane
    { t: summon2 - 0.04, value: 1.0 },
    { t: summon2 + 0.45, value: 1.11, ease: "quint" },       // Push in for stripe + Quick Look
    { t: sql + 0.45, value: 1.13 },
    { t: openFolio - 0.04, value: 1.12 },
    { t: openFolio + 0.42, value: 1.0, ease: "quint" },      // Pull wide for real Omarchy Folio
    { t: summon3 - 0.04, value: 1.0 },
    { t: summon3 + 0.42, value: 1.12, ease: "quint" },       // Push in for fil -> Tab -> bindings
    { t: openPlain - 0.04, value: 1.12 },
    { t: openPlain + 0.42, value: 1.0, ease: "quint" },      // Pull wide for real Omarchy Plain
    { t: summon4 - 0.04, value: 1.0 },
    { t: summon4 + 0.42, value: 1.10, ease: "quint" },       // Push in for Ctrl+P -> OpenCode -> Ctrl+K
    { t: actions + 0.65, value: 1.12 },
    { t: openTerm - 0.04, value: 1.12 },
    { t: openTerm + 0.40, value: 1.0, ease: "quint" },       // Pull wide for fresh foot terminal
    { t: outroStart - 0.02, value: 1.0 },
    { t: outroStart + 0.22, value: 0.94, ease: "quint" },
  ];

  const camPanX = [
    { t: 0.0, value: 0 },
    { t: jumpLive, value: 0 },
    { t: sql + 0.45, value: -14 },
    { t: openFolio + 0.40, value: 0 },
    { t: tab + 0.45, value: 12 },
    { t: openPlain + 0.40, value: 0 },
    { t: actions + 0.65, value: -10 },
    { t: openTerm + 0.40, value: 0 },
    { t: outroStart, value: 0 },
  ];

  const camPanY = [
    { t: 0.0, value: 0 },
    { t: Math.max(0.1, summon - 0.05), value: 0 },
    { t: summon + 0.52, value: 52, ease: "quint" },
    { t: jumpLive - 0.04, value: 52 },
    { t: jumpLive + 0.40, value: 12, ease: "quint" },
    { t: summon2 - 0.04, value: 12 },
    { t: summon2 + 0.45, value: 54, ease: "quint" },
    { t: openFolio - 0.04, value: 54 },
    { t: openFolio + 0.42, value: 12, ease: "quint" },
    { t: summon3 - 0.04, value: 12 },
    { t: summon3 + 0.42, value: 54, ease: "quint" },
    { t: openPlain - 0.04, value: 54 },
    { t: openPlain + 0.42, value: 12, ease: "quint" },
    { t: summon4 - 0.04, value: 12 },
    { t: summon4 + 0.42, value: 52, ease: "quint" },
    { t: openTerm - 0.04, value: 52 },
    { t: openTerm + 0.40, value: 12, ease: "quint" },
    { t: outroStart, value: 12 },
  ];

  // Crisp editorial super-titles aligned to every search AND every completed action payoff
  const titles = [
    {
      id: "hook",
      t0: 0.08,
      t1: summon + 0.30,
      eyebrow: "OMARCHY RECALL",
      headline: "One shortcut. Everything you work in.",
    },
    {
      id: "live",
      t0: summon + 0.45,
      t1: jumpLive - 0.06,
      eyebrow: "LIVE AGENTS",
      headline: "See every running agent at a glance.",
    },
    {
      id: "jump_payoff",
      t0: jumpLive + 0.05,
      t1: summon2 - 0.12,
      eyebrow: "FOCUS LIVE PANE",
      headline: "Hit Enter. Land straight in the session.",
    },
    {
      id: "simd",
      t0: stripe + 0.02,
      t1: sql - 0.08,
      eyebrow: "BLOOD SIMD ENGINE",
      headline: "137,000 docs searched in ",
      accent: "115 µs.",
    },
    {
      id: "quicklook",
      t0: sql + 0.04,
      t1: openFolio - 0.06,
      eyebrow: "QUICK LOOK + ACTIONS",
      headline: "Preview SQL — then jump straight to ",
      accent: "Folio.",
    },
    {
      id: "folio_payoff",
      t0: openFolio + 0.08,
      t1: summon3 - 0.12,
      eyebrow: "NATIVE FILE MANAGER",
      headline: "Revealed directly in Omarchy Folio.",
    },
    {
      id: "tab",
      t0: fil + 0.04,
      t1: openPlain - 0.06,
      eyebrow: "PREFIX CHIPS",
      headline: "Type three letters. Hit ",
      accent: "Tab.",
    },
    {
      id: "plain_payoff",
      t0: openPlain + 0.08,
      t1: summon4 - 0.12,
      eyebrow: "NATIVE EDITOR",
      headline: "Press Enter. Right into Omarchy Plain.",
    },
    {
      id: "scopes",
      t0: scopes + 0.04,
      t1: opencode - 0.08,
      eyebrow: "ZERO CONFIG",
      headline: "Auto-discovers every Omarchy agent.",
    },
    {
      id: "opencode",
      t0: opencode + 0.04,
      t1: actions - 0.08,
      eyebrow: "IN-PROCESS SQLITE WAL",
      headline: "Reads OpenCode sessions directly.",
    },
    {
      id: "actions",
      t0: actions + 0.08,
      t1: openTerm - 0.06,
      eyebrow: "CONTEXT ACTIONS",
      headline: "Jump, resume, or launch a shell.",
    },
    {
      id: "term_payoff",
      t0: openTerm + 0.08,
      t1: outroStart - 0.08,
      eyebrow: "PROJECT TERMINAL",
      headline: "Drops you straight into the repo.",
    },
  ];

  // Frosted 3D hardware keycap pulses on exact shortcuts & Enter confirmations
  const keyPulses = [
    { id: "hero_shortcut", keys: ["Super", "Shift", "R"], t0: 0.18, pressAt: summon - 0.06, t1: summon + 0.34, placement: "hero" },
    { id: "enter_live", keys: ["Enter"], t0: jumpLive - 0.24, pressAt: jumpLive, t1: jumpLive + 0.45, placement: "corner" },
    { id: "ctrl_k_folio", keys: ["Ctrl", "K"], t0: openFilesMenu - 0.12, pressAt: openFilesMenu, t1: openFilesMenu + 0.65, placement: "corner" },
    { id: "enter_folio", keys: ["Enter"], t0: openFolio - 0.20, pressAt: openFolio, t1: openFolio + 0.45, placement: "corner" },
    { id: "tab_pulse", keys: ["Tab"], t0: tab - 0.18, pressAt: tab, t1: tab + 0.55, placement: "corner" },
    { id: "enter_plain", keys: ["Enter"], t0: openPlain - 0.20, pressAt: openPlain, t1: openPlain + 0.45, placement: "corner" },
    { id: "ctrl_p_pulse", keys: ["Ctrl", "P"], t0: scopes - 0.12, pressAt: scopes, t1: scopes + 0.65, placement: "corner" },
    { id: "ctrl_k_term", keys: ["Ctrl", "K"], t0: actions + 0.65, pressAt: actions + 0.82, t1: actions + 1.45, placement: "corner" },
    { id: "enter_term", keys: ["Enter"], t0: openTerm - 0.20, pressAt: openTerm, t1: openTerm + 0.45, placement: "corner" },
  ];

  return {
    trimStart,
    totalDuration,
    outroStart,
    outroDuration,
    endFootage,
    camScale,
    camPanX,
    camPanY,
    titles,
    keyPulses,
    events: e,
  };
}
