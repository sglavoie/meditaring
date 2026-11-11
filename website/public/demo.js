// The home page's two small demos: a cyclic sigh you can mark returns on, and a tree of sample
// sits whose rings you can pick, laid out as the app lays them out (Meditaring/Rings/RingLayout.swift).
const reduceMotion = matchMedia("(prefers-reduced-motion: reduce)");

/* ---------- The words, in the page's language ---------- */

// Each page says its language in <html lang>; the demos speak it, in the app's own words
// (Meditaring/Localizable.xcstrings). French puts a narrow no-break space before : ; ? !
const NNBSP = "\u202f";
const en = {
    locale: "en-US",
    phases: ["In through the nose", "A little more", "Out slowly through the mouth"],
    paused: "Paused",
    pausedMeta: "Paused. The breath stands still. Tap to resume.",
    invite: "Tap anywhere when you notice your mind has wandered.",
    cameBack: (n) => ["You came back ", n === 1 ? "once" : `${n} times`, ". Each one is the practice, not a mistake."],
    pause: "pause",
    resume: "resume",
    practices: ["Natural breath", "Cyclic sigh", "Box breathing", "Body scan", "Loving-kindness", "Open awareness"],
    words: { 3: "restless", 9: "rain on the window", 17: "lighter after", 24: "the kettle, then quiet" },
    resting: (sits, time, returns) => `${plural(sits, "sit", "sits")}, ${time} sat, ${returns} returns. Tap a ring.`,
    rest: (days) => `A ${days}-day rest. Missed days leave a thin dormant line; nothing withers.`,
    month: (name, sits, time, returns) => `${name}, in the heartwood: ${plural(sits, "sit", "sits")}, ${time}, ${plural(returns, "return", "returns")}.`,
    sit: (date, evening, practice, minutes, returns) =>
        `${date}, ${evening ? "evening" : "morning"}. ${practice}, ${minutes} min, came back ${returns === 1 ? "once" : `${returns} times`}.`,
    knots: (numbers) => ` The ${numbers.map((n) => `${n}th`).join(" and ")} sit left a knot.`,
};
const fr = {
    locale: "fr-FR",
    phases: ["Inspire par le nez", "Un peu plus", "Expire lentement par la bouche"],
    paused: "En pause",
    pausedMeta: "En pause. Le souffle reste immobile. Touche pour reprendre.",
    invite: "Touche n’importe où quand tu remarques que ton attention a dérivé.",
    cameBack: (n) => ["Ton attention est revenue ", n === 1 ? "une fois" : `${n} fois`, ". Chaque retour est la pratique, pas une erreur."],
    pause: "mets en pause",
    resume: "reprends",
    practices: ["Respiration naturelle", "Soupir cyclique", "Respiration carrée", "Scan corporel", "Bienveillance", "Présence ouverte"],
    words: { 3: "agitation", 9: "la pluie sur la vitre", 17: "plus de légèreté après", 24: "la bouilloire, puis le calme" },
    resting: (sits, time, returns) => `${plural(sits, "assise", "assises")}, ${time} de pratique, ${plural(returns, "retour", "retours")}. Touche un cerne.`,
    rest: (days) => `Un repos de ${days} jours. Les jours sans assise laissent une fine ligne de repos${NNBSP}; rien ne dépérit.`,
    month: (name, sits, time, returns) => `${name}, dans le bois de cœur${NNBSP}: ${plural(sits, "assise", "assises")}, ${time}, ${plural(returns, "retour", "retours")}.`,
    sit: (date, evening, practice, minutes, returns) =>
        `${date}, ${evening ? "soir" : "matin"}. ${practice}, ${minutes} min, ${plural(returns, "retour", "retours")}.`,
    knots: (numbers) => numbers.length === 1
        ? ` La ${numbers[0]}e assise a laissé un nœud.`
        : ` Les ${numbers.map((n) => `${n}e`).join(" et ")} assises ont chacune laissé un nœud.`,
};
const es = {
    locale: "es-ES",
    phases: ["Inhala por la nariz", "Un poco más", "Exhala despacio por la boca"],
    paused: "En pausa",
    pausedMeta: "En pausa. La respiración se queda quieta. Toca para reanudar.",
    invite: "Toca en cualquier sitio cuando notes que tu mente se ha ido.",
    cameBack: (n) => ["Volviste ", n === 1 ? "una vez" : `${n} veces`, ". Cada una es la práctica, no un error."],
    pause: "pausa",
    resume: "reanuda",
    practices: ["Respiración natural", "Suspiro cíclico", "Respiración cuadrada", "Escaneo corporal", "Bondad amorosa", "Conciencia abierta"],
    words: { 3: "inquietud", 9: "lluvia en la ventana", 17: "más ligereza después", 24: "la tetera, luego silencio" },
    resting: (sits, time, returns) => `${plural(sits, "sesión", "sesiones")}, ${time} de práctica, ${plural(returns, "regreso", "regresos")}. Toca un anillo.`,
    rest: (days) => `Un descanso de ${days} días. Los días sin sesión dejan una fina línea de reposo; nada se marchita.`,
    month: (name, sits, time, returns) => `${name}, en el corazón de la madera: ${plural(sits, "sesión", "sesiones")}, ${time}, ${plural(returns, "regreso", "regresos")}.`,
    sit: (date, evening, practice, minutes, returns) =>
        `${date}, ${evening ? "anochecer" : "mañana"}. ${practice}, ${minutes} min, ${plural(returns, "regreso", "regresos")}.`,
    knots: (numbers) => numbers.length === 1
        ? ` La ${numbers[0]}.ª sesión dejó un nudo.`
        : ` Las sesiones ${numbers.map((n) => `${n}.ª`).join(" y ")} dejaron un nudo cada una.`,
};
const words = { en, fr, es }[document.documentElement.lang] ?? en;
// Dates as the locale writes them, with the first letter up when one opens a sentence.
const capitalized = (text) => text.charAt(0).toLocaleUpperCase(words.locale) + text.slice(1);

/* ---------- The sit ---------- */

function sit() {
    const screen = document.getElementById("demo-sit");
    if (!screen) return;
    const prompt = screen.querySelector(".prompt");
    const meta = screen.querySelector(".meta");
    const glow = screen.querySelector(".glow");
    const open = screen.querySelector(".open");
    const core = screen.querySelector(".core");
    const pauseButton = document.querySelector("[data-sit=pause]");

    // A cyclic sigh: a nasal inhale, a 1 s top-up, then a long exhale, as the app's default timing.
    const phases = [
        { seconds: 4, from: 0, to: 0.8, text: words.phases[0] },
        { seconds: 1, from: 0.8, to: 1, text: words.phases[1] },
        { seconds: 8, from: 1, to: 0, text: words.phases[2] },
    ];
    const cycle = phases.reduce((sum, p) => sum + p.seconds, 0);
    const ease = (t) => 0.5 - Math.cos(Math.PI * t) / 2;

    let elapsed = 0, last = null, paused = false, visible = true, returns = 0, lastReturn = -Infinity;

    function fullness(time) {
        let t = time % cycle;
        for (const p of phases) {
            if (t < p.seconds) return { phase: p, value: p.from + (p.to - p.from) * ease(t / p.seconds) };
            t -= p.seconds;
        }
        return { phase: phases[0], value: 0 };
    }

    function draw() {
        const { phase, value } = fullness(elapsed);
        if (prompt.textContent !== phase.text && !paused) prompt.textContent = phase.text;
        const still = reduceMotion.matches;
        const scale = still ? 0.9 : 0.72 + 0.28 * value;
        open.style.transform = `scale(${scale})`;
        core.style.transform = `scale(${still ? 1 : 0.85 + 0.15 * value})`;
        glow.style.opacity = still ? "0.25" : String(0.15 + 0.85 * value);
    }

    function describe() {
        if (paused) {
            meta.textContent = words.pausedMeta;
            return;
        }
        if (returns === 0) {
            meta.textContent = words.invite;
            return;
        }
        const [before, count, after] = words.cameBack(returns);
        meta.replaceChildren(before, Object.assign(document.createElement("strong"), { textContent: count }), after);
    }

    function frame(now) {
        if (last !== null && !paused) elapsed += Math.min(0.1, (now - last) / 1000);
        last = now;
        draw();
        if (visible) requestAnimationFrame(frame);
        else last = null;
    }

    function ripple(x, y) {
        const ring = document.createElement("span");
        ring.className = "ripple";
        ring.style.left = `${x}px`;
        ring.style.top = `${y}px`;
        screen.append(ring);
        ring.addEventListener("animationend", () => ring.remove());
    }

    function markReturn(x, y) {
        if (paused) return setPaused(false);
        const now = performance.now();
        if (now - lastReturn < 800) return; // Presses less than 0.8 s apart count once, as in the app.
        lastReturn = now;
        returns += 1;
        ripple(x, y);
        describe();
    }

    function setPaused(on) {
        paused = on;
        prompt.textContent = on ? words.paused : fullness(elapsed).phase.text;
        pauseButton.textContent = on ? words.resume : words.pause;
        describe();
    }

    screen.addEventListener("pointerup", (event) => {
        if (event.pointerType === "mouse" && event.button !== 0) return;
        const box = screen.getBoundingClientRect();
        markReturn(event.clientX - box.left, event.clientY - box.top);
    });
    screen.addEventListener("keydown", (event) => {
        if (event.key !== "Enter" && event.key !== " ") return;
        event.preventDefault();
        markReturn(screen.clientWidth / 2, screen.clientHeight * 0.38);
    });
    pauseButton.addEventListener("click", () => setPaused(!paused));
    document.querySelector("[data-sit=return]").addEventListener("click", () =>
        markReturn(screen.clientWidth / 2, screen.clientHeight * 0.38));

    new IntersectionObserver(([entry]) => {
        const was = visible;
        visible = entry.isIntersecting;
        if (visible && !was) requestAnimationFrame(frame);
    }).observe(screen);

    describe();
    requestAnimationFrame(frame);
}

/* ---------- The tree ---------- */

// SplitMix64's little cousin: a seeded generator, so the sample tree is the same on every visit.
function seeded(seed) {
    return () => {
        seed = (seed + 0x6d2b79f5) | 0;
        let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
        t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
        return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
}

const DAY = 86_400_000;
const milestones = new Set([10, 50, 100]);

function sampleSits(today) {
    const random = seeded(7);
    const sits = [];
    let count = 0;
    const start = new Date(today.getFullYear(), today.getMonth() - 5, 3);
    for (let day = start; day <= today; day = new Date(day.getTime() + DAY)) {
        if (random() < 0.26) continue; // A day off leaves a thin dormant line, never a scar.
        const sitsToday = random() < 0.12 ? 2 : 1;
        for (let i = 0; i < sitsToday; i++) {
            count += 1;
            const minutes = [5, 5, 7, 10, 10, 12, 15, 20][Math.floor(random() * 8)];
            const at = new Date(day.getFullYear(), day.getMonth(), day.getDate(), i ? 21 : 7 + Math.floor(random() * 3), Math.floor(random() * 60));
            sits.push({
                at, minutes, number: count,
                returns: Math.round(minutes * (0.2 + random() * 0.5)),
                practice: words.practices[Math.floor(random() * words.practices.length)],
            });
        }
    }
    return sits;
}

// Wood from late spring and summer is paler, wood towards winter darker and redder.
function season(date) {
    const day = (date - new Date(date.getFullYear(), 0, 1)) / DAY;
    return Math.cos(((day - 196) / 365) * 2 * Math.PI); // 1 in mid-July, -1 in mid-January.
}

function layout(sits, today) {
    const sapwoodFrom = new Date(today.getFullYear(), today.getMonth(), today.getDate() - 27);
    const rings = [];
    let month = null;
    for (const s of sits) {
        if (s.at < sapwoodFrom) {
            const key = `${s.at.getFullYear()}-${s.at.getMonth()}`;
            if (!month || month.key !== key) {
                month = { kind: "month", key, at: s.at, sits: 0, minutes: 0, returns: 0, knots: [] };
                rings.push(month);
            }
            month.sits += 1;
            month.minutes += s.minutes;
            month.returns += s.returns;
            if (milestones.has(s.number)) month.knots.push(s.number);
            continue;
        }
        const previous = rings[rings.length - 1];
        const gap = previous && previous.at ? Math.round((startOfDay(s.at) - startOfDay(previous.lastAt || previous.at)) / DAY) - 1 : 0;
        if (gap >= 2 && previous.kind !== "month") rings.push({ kind: "rest", days: gap, at: null });
        const sameDay = previous && previous.kind === "sit" && startOfDay(previous.at).getTime() === startOfDay(s.at).getTime();
        rings.push({ kind: "sit", ...s, word: words.words[rings.length] || "", knots: milestones.has(s.number) ? [s.number] : [], sameDay });
    }
    for (const r of rings) if (r.kind === "month") r.lastAt = r.at;
    // Widths: a sit by the square root of its length, a month by its time, a rest a hairline.
    for (const r of rings) {
        r.width = r.kind === "sit" ? Math.sqrt(r.minutes) : r.kind === "month" ? Math.sqrt(r.minutes) * 1.15 : 0.6;
    }
    return rings;
}

function startOfDay(date) {
    return new Date(date.getFullYear(), date.getMonth(), date.getDate());
}

// The same wobble for every ring, so they nest the way a trunk's do.
const wobble = (angle) => 1 + 0.018 * Math.sin(3 * angle + 1.1) + 0.011 * Math.sin(5 * angle + 2.3) + 0.006 * Math.sin(9 * angle);

const minutesText = (m) => (m >= 60 ? `${Math.floor(m / 60)} h ${m % 60 ? `${m % 60} min` : ""}`.trim() : `${m} min`);
const plural = (n, one, many) => (n === 1 ? `1 ${one}` : `${n} ${many}`);

function tree() {
    const canvas = document.getElementById("demo-tree");
    if (!canvas) return;
    const label = document.getElementById("ring-label");
    const inward = document.getElementById("ring-in");
    const outward = document.getElementById("ring-out");
    const context = canvas.getContext("2d");
    const today = new Date();
    const sits = sampleSits(today);
    const rings = layout(sits, today);
    const dark = matchMedia("(prefers-color-scheme: dark)");
    let selected = -1;

    const total = rings.reduce((sum, r) => sum + r.width, 0);
    const minutes = sits.reduce((sum, s) => sum + s.minutes, 0);
    const resting = words.resting(sits.length, minutesText(minutes), sits.reduce((s, x) => s + x.returns, 0));

    function radii(size) {
        const outer = size * 0.43, pith = size * 0.028;
        let r = pith;
        return rings.map((ring) => {
            const inner = r;
            r += ((outer - pith) * ring.width) / total;
            return { inner, outer: r };
        });
    }

    function path(radius, cx, cy) {
        context.beginPath();
        for (let i = 0; i <= 180; i++) {
            const a = (i / 180) * 2 * Math.PI;
            const r = radius * wobble(a);
            const x = cx + r * Math.cos(a), y = cy + r * Math.sin(a);
            i ? context.lineTo(x, y) : context.moveTo(x, y);
        }
        context.closePath();
    }

    function woodColour(ring, lightness) {
        // Sapwood is pale; month rings, in the heartwood, darker and warmer.
        const s = ring.kind === "month" ? season(ring.at) : ring.at ? season(ring.at) : 0;
        const heart = ring.kind === "month";
        const h = 32 - s * 3 - (heart ? 4 : 0);
        const sat = (heart ? 46 : 42) - s * 4;
        const l = (heart ? 54 : 70) + s * 5 + lightness - (dark.matches ? 8 : 0);
        return `hsl(${h} ${sat}% ${l}%)`;
    }

    function draw() {
        const ratio = window.devicePixelRatio || 1;
        const size = canvas.clientWidth;
        if (!size) return;
        canvas.width = Math.round(size * ratio);
        canvas.height = Math.round(size * ratio);
        context.setTransform(ratio, 0, 0, ratio, 0, 0);
        const c = size / 2;
        const spans = radii(size);
        const outer = spans[spans.length - 1].outer;

        // Bark, thick and rough, under a soft shadow.
        context.save();
        context.shadowColor = dark.matches ? "rgb(0 0 0 / 0.55)" : "rgb(60 40 20 / 0.32)";
        context.shadowBlur = size * 0.05;
        context.shadowOffsetY = size * 0.02;
        context.beginPath();
        for (let i = 0; i <= 240; i++) {
            const a = (i / 240) * 2 * Math.PI;
            const rough = 1 + 0.012 * Math.sin(37 * a) + 0.008 * Math.sin(61 * a + 1) + 0.006 * Math.sin(89 * a + 2);
            const r = (outer + size * 0.045) * wobble(a) * rough;
            const x = c + r * Math.cos(a), y = c + r * Math.sin(a);
            i ? context.lineTo(x, y) : context.moveTo(x, y);
        }
        context.closePath();
        context.fillStyle = dark.matches ? "#3a2a1f" : "#5b4130";
        context.fill();
        context.restore();
        path(outer + size * 0.012, c, c);
        context.fillStyle = dark.matches ? "#6d5440" : "#8f6e50"; // The cambium, between bark and wood.
        context.fill();

        // Rings, outermost first: each a pale earlywood band closed by a darker latewood line.
        for (let i = rings.length - 1; i >= 0; i--) {
            const ring = rings[i], span = spans[i];
            path(span.outer, c, c);
            context.fillStyle = ring.kind === "rest" ? woodColour(ring, -14) : woodColour(ring, 0);
            context.fill();
            if (ring.kind !== "rest") {
                context.lineWidth = Math.max(0.6, (span.outer - span.inner) * 0.16);
                context.strokeStyle = woodColour(ring, -16);
                path(span.outer - context.lineWidth / 2, c, c);
                context.stroke();
            }
        }
        // The pith.
        context.beginPath();
        context.arc(c, c, spans[0].inner, 0, 2 * Math.PI);
        context.fillStyle = dark.matches ? "#6b4c32" : "#8c6644";
        context.fill();

        // Knots: the 10th, 50th and 100th sits, each at its own place round its ring.
        for (let i = 0; i < rings.length; i++) {
            for (const n of rings[i].knots) {
                const a = (n * 2.39996) % (2 * Math.PI);
                const r = ((spans[i].inner + spans[i].outer) / 2) * wobble(a);
                const k = Math.max(2.2, (spans[i].outer - spans[i].inner) * 0.4);
                context.beginPath();
                context.ellipse(c + r * Math.cos(a), c + r * Math.sin(a), k * 1.4, k, a, 0, 2 * Math.PI);
                context.fillStyle = dark.matches ? "#4a3322" : "#6e4c30";
                context.fill();
            }
        }

        // A soft light from the upper left, as on a morning slice.
        const light = context.createRadialGradient(c * 0.7, c * 0.6, 0, c, c, outer * 1.1);
        light.addColorStop(0, dark.matches ? "rgb(255 220 170 / 0.14)" : "rgb(255 250 235 / 0.28)");
        light.addColorStop(1, "rgb(0 0 0 / 0.08)");
        path(outer, c, c);
        context.fillStyle = light;
        context.fill();

        // The ring picked, outlined in amber.
        if (selected >= 0) {
            const span = spans[selected];
            context.lineWidth = 2.2;
            context.strokeStyle = "#e0a43c";
            path(span.inner, c, c);
            context.stroke();
            path(span.outer, c, c);
            context.stroke();
        }
    }

    function describe() {
        inward.disabled = selected === 0;
        outward.disabled = selected === rings.length - 1;
        if (selected < 0) {
            label.textContent = resting;
            return;
        }
        const ring = rings[selected];
        const parts = [];
        if (ring.kind === "rest") {
            label.textContent = words.rest(ring.days);
            return;
        }
        if (ring.kind === "month") {
            const name = capitalized(ring.at.toLocaleDateString(words.locale, { month: "long", year: "numeric" }));
            parts.push(words.month(name, ring.sits, minutesText(ring.minutes), ring.returns));
        } else {
            const date = capitalized(ring.at.toLocaleDateString(words.locale, { weekday: "long", month: "long", day: "numeric" }));
            parts.push(words.sit(date, ring.at.getHours() >= 18, ring.practice, ring.minutes, ring.returns));
        }
        if (ring.knots.length) parts.push(words.knots(ring.knots));
        label.replaceChildren(...parts);
        if (ring.word) label.append(" ", Object.assign(document.createElement("q"), { textContent: ring.word }));
    }

    function select(index) {
        selected = index;
        describe();
        draw();
    }

    canvas.addEventListener("click", (event) => {
        const box = canvas.getBoundingClientRect();
        const x = event.clientX - box.left - box.width / 2, y = event.clientY - box.top - box.height / 2;
        const a = Math.atan2(y, x);
        const r = Math.hypot(x, y) / wobble(a < 0 ? a + 2 * Math.PI : a);
        const spans = radii(box.width);
        if (r > spans[spans.length - 1].outer + box.width * 0.05 || r < spans[0].inner) return select(-1);
        // A tap that just misses a thin ring takes the nearest one.
        let best = -1, distance = Infinity;
        spans.forEach((span, i) => {
            const d = r < span.inner ? span.inner - r : r > span.outer ? r - span.outer : 0;
            if (d < distance) { distance = d; best = i; }
        });
        select(best === selected ? -1 : best);
    });
    canvas.addEventListener("keydown", (event) => {
        const step = { ArrowUp: 1, ArrowRight: 1, ArrowDown: -1, ArrowLeft: -1 }[event.key];
        if (event.key === "Escape") return select(-1);
        if (!step) return;
        event.preventDefault();
        const start = selected < 0 ? (step > 0 ? -1 : rings.length) : selected;
        select(Math.min(rings.length - 1, Math.max(0, start + step)));
    });
    inward.addEventListener("click", () => select(selected < 0 ? rings.length - 1 : Math.max(0, selected - 1)));
    outward.addEventListener("click", () => select(selected < 0 ? rings.length - 1 : Math.min(rings.length - 1, selected + 1)));
    new ResizeObserver(draw).observe(canvas);
    dark.addEventListener("change", draw);
    describe();
}

/* ---------- The six small trees ---------- */

// One small slice per practice, each grown from its own seed: a sketch of the tree it keeps, not
// real sits. Colours come from the stylesheet, so they follow the page's appearance.
function minis() {
    const svg = "http://www.w3.org/2000/svg";
    for (const figure of document.querySelectorAll("svg.mini")) {
        const name = figure.dataset.tree;
        const random = seeded([...name].reduce((h, c) => Math.imul(h ^ c.charCodeAt(0), 16777619), 2166136261));
        const phase = random() * 6.28, lean = 0.6 + random() * 0.8;
        const shape = (a) => 1 + lean * (0.022 * Math.sin(3 * a + phase) + 0.014 * Math.sin(5 * a + 2 * phase) + 0.007 * Math.sin(9 * a));
        const outline = (radius, rough = 0) => {
            let d = "";
            for (let i = 0; i <= 96; i++) {
                const a = (i / 96) * 2 * Math.PI;
                const r = radius * shape(a) * (1 + rough * (Math.sin(23 * a + phase) + 0.6 * Math.sin(41 * a)));
                d += `${i ? "L" : "M"}${(50 + r * Math.cos(a)).toFixed(2)} ${(50 + r * Math.sin(a)).toFixed(2)}`;
            }
            return `${d}Z`;
        };
        const add = (cls, d) => {
            const el = document.createElementNS(svg, "path");
            el.setAttribute("class", cls);
            el.setAttribute("d", d);
            figure.append(el);
        };
        const count = 8 + Math.floor(random() * 7);
        const widths = Array.from({ length: count }, () => 0.35 + random() ** 1.6 * 1.4);
        const total = widths.reduce((a, b) => a + b, 0);
        add("bark", outline(44, 0.008));
        add("cambium", outline(41.2));
        // Outermost first, so each smaller ring is laid on top of the one around it.
        let r = 40;
        for (let i = count - 1; i >= 0; i--) {
            add(i < count * 0.45 ? "heart" : "sap", outline(r));
            add("late", outline(r));
            r -= (widths[i] / total) * 38;
        }
        add("pith", outline(2));
    }
}

sit();
tree();
minis();
