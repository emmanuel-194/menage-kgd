'use strict';
// Date et heure « locales » de l'entreprise (Québec par défaut), indépendantes du fuseau du serveur.
const TZ = process.env.APP_TIMEZONE || 'America/Toronto';

function parts(date = new Date()) {
  const fmt = new Intl.DateTimeFormat('en-CA', {
    timeZone: TZ, year: 'numeric', month: '2-digit', day: '2-digit',
    hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
  });
  const o = {};
  for (const p of fmt.formatToParts(date)) o[p.type] = p.value;
  return o;
}

const todayISO = (d) => { const p = parts(d); return `${p.year}-${p.month}-${p.day}`; };
const nowHHMM = (d) => { const p = parts(d); return `${p.hour}:${p.minute}`; };

module.exports = { todayISO, nowHHMM, TZ };
