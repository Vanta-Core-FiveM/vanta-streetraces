// vanta-streetraces page: the start lights and the racers / prize pool. Display only; the server runs the race.
(() => {
    const IN_GAME = typeof window.GetParentResourceName === 'function';
    const $ = (id) => document.getElementById(id);
    const num = (n) => (Number.isFinite(Number(n)) ? Number(n) : 0);
    const lights = [...document.querySelectorAll('#lights i')];
    let hideTimer = null;

    function resetLights() { lights.forEach((l) => l.classList.remove('is-red', 'is-green')); }

    function show() {
        clearTimeout(hideTimer);
        $('race').classList.remove('is-hidden');
    }

    window.addEventListener('message', (e) => {
        const m = e.data || {};
        const d = m.data || {};
        if (m.action === 'info') {
            $('racers').textContent = String(num(d.racers));
            $('pot').textContent = `${String(d.currency ?? '$').slice(0, 3)}${num(d.pot).toLocaleString('en-US')}`;
            if (d.show) show();
        } else if (m.action === 'lights') {
            resetLights();
            show();
        } else if (m.action === 'countdown') {
            const left = num(d.left);
            if (left <= 0) {
                lights.forEach((l) => { l.classList.remove('is-red'); l.classList.add('is-green'); });
            } else {
                // one more red light each second, from the left
                lights.forEach((l, i) => l.classList.toggle('is-red', i < lights.length - left + 1));
            }
        } else if (m.action === 'hide') {
            hideTimer = setTimeout(() => { $('race').classList.add('is-hidden'); resetLights(); }, 600);
        }
    });

    if (IN_GAME) {
        fetch(`https://${GetParentResourceName()}/vantaAccent`, { method: 'POST', body: '{}' }).then((r) => r.json()).then((d) => {
            if (d && /^#[0-9a-f]{3,8}$/i.test(d.accent || '')) document.documentElement.style.setProperty('--v-accent', d.accent);
        }).catch(() => {});
    } else {
        // browser preview: a race with three lights on
        document.body.style.background = 'linear-gradient(180deg, #4b5563, #1f2937)';
        window.postMessage({ action: 'info', data: { racers: 4, pot: 12000, currency: '$', show: true } }, '*');
        window.postMessage({ action: 'countdown', data: { left: 3 } }, '*');
    }
})();
