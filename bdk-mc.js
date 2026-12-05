/* Bahir Dar City SC — Match Centre v4 (/match-centre/<id>)
   Scoreboard with running clock and possession rings; tabs: Events · Line-ups · Stats · Table.
   Reads /bdk-admin/api.php?a=match&id=… (and standings). bdk-live.js hands this page over via window.bdkMatchCentre. */
(function(){
  'use strict';
  if (window.bdkMatchCentre) return;
  var API = '/bdk-admin/api.php?a=';
  function api(q){ return fetch(API + q + '&_=' + Date.now(), {credentials:'same-origin'}).then(function(r){ if (!r.ok) throw r.status; return r.json(); }); }
  function esc(s){ return String(s == null ? '' : s).replace(/[&<>"']/g, function(c){ return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]; }); }
  function short(n){ n = String(n || '').trim(); var p = n.split(/\s+/); return p.length > 1 ? p[0] + ' ' + p[1].charAt(0) + '.' : n; }
  function initials(n){ return String(n || '').split(/\s+/).slice(0, 2).map(function(w){ return w.charAt(0); }).join('').toUpperCase(); }

  if (window.bdkI18nAdd) window.bdkI18nAdd({
    'Events':'ክስተቶች','Line-ups':'አሰላለፍ','Stats':'ስታቲስቲክስ','Table':'ሰንጠረዥ','Goals':'ጎሎች','Cards':'ካርዶች','Substitutions':'ቅያሪዎች',
    'Live commentary':'የቀጥታ ዘገባ','Substitutes':'ተጠባባቂዎች','Match officials':'ዳኞች','Referee':'ዋና ዳኛ','Assistant referee':'ረዳት ዳኛ',
    'Fourth official':'አራተኛ ዳኛ','General':'አጠቃላይ','Attack':'ማጥቃት','Defence':'መከላከል','Distribution':'ኳስ ቅብብል','Discipline':'ዲሲፕሊን',
    'Ball possession':'ኳስ ቁጥጥር','Offsides':'ከጨዋታ ውጪ','Corner kicks':'የማዕዘን ምት','Total shots':'ጠቅላላ ሙከራ','Shots on target':'ኢላማውን የጠበቀ',
    'Shots off target':'ኢላማውን የሳተ','Shots blocked':'የተመለሰ ሙከራ','Tackles':'ታክል','Saves':'የግብ ጠባቂ ማዳን','Passes':'ቅብብል',
    'Completed passes':'የተሳካ ቅብብል','Fouls':'ጥፋቶች','Yellow cards':'ቢጫ ካርዶች','Red cards':'ቀይ ካርዶች','Full-time':'ተጠናቀቀ','Half-time':'እረፍት',
    'Live':'በቀጥታ','Own goal':'በራስ ግብ','Penalty':'ፍጹም ቅጣት ምት','Assist':'ያቀበለው','No goals yet.':'እስካሁን ጎል የለም።','No cards.':'ካርድ የለም።',
    'No substitutions yet.':'እስካሁን ቅያሪ የለም።','Full table':'ሙሉ ሰንጠረዥ','Statistics will appear here during the match.':'ስታቲስቲክስ በጨዋታው ወቅት ይታያል።',
    'The line-up will appear here before kick-off.':'አሰላለፉ ከጨዋታው በፊት ይታያል።','Match not found.':'ጨዋታው አልተገኘም።'
  });

  var CSS = '' +
  'html.mx-on #bdkHero{display:none!important}' +
  '.mx{--n:#0a2463;--n2:#071a47;--sky:#1e9be0;--gold:#f2c14e;--line:#e7ecf3;--mut:#64748b;max-width:980px;margin:0 auto;padding:0 12px 40px;font-family:Inter,"Noto Sans Ethiopic",system-ui,sans-serif;color:#0f172a}' +
  '.mx-head{background:linear-gradient(160deg,var(--n) 0%,#123a8c 60%,#0f5fa8 100%);color:#fff;border-radius:20px;padding:16px 14px 18px;position:relative;overflow:hidden}' +
  '.mx-head:after{content:"";position:absolute;left:0;right:0;bottom:0;height:4px;background:linear-gradient(90deg,var(--sky),var(--gold))}' +
  '.mx-comp{text-align:center;font:600 13px/1.3 Inter,sans-serif;letter-spacing:.06em;text-transform:uppercase;color:#bfe3f7;margin-bottom:12px}' +
  '.mx-row{display:grid;grid-template-columns:1fr auto 1fr;align-items:center;gap:8px}' +
  '.mx-team{text-align:center;position:relative}.mx-team b{display:block;font-size:16px;margin-top:8px;line-height:1.2}' +
  '.mx-ring{width:92px;height:92px;margin:0 auto;border-radius:50%;padding:5px;background:conic-gradient(var(--c) calc(var(--p)*1%),rgba(255,255,255,.18) 0);position:relative}' +
  '.mx-ring>div{width:100%;height:100%;border-radius:50%;background:#fff;display:flex;align-items:center;justify-content:center}' +
  '.mx-ring img{width:62px;height:62px;object-fit:contain}.mx-ring .ini{font:800 22px Oswald,sans-serif;color:var(--n)}' +
  '.mx-pc{font-size:14px;font-weight:700;margin-top:4px;opacity:.9}' +
  '.mx-yc{position:absolute;top:0;min-width:20px;height:24px;padding:0 5px;border-radius:3px;background:#facc15;color:#111;font:800 13px/24px Inter,sans-serif}' +
  '.mx-team.h .mx-yc{left:4px}.mx-team.a .mx-yc{right:4px}.mx-rc{background:#dc2626;color:#fff;top:28px}' +
  '.mx-score{text-align:center;min-width:120px}.mx-score .s{font:700 60px/1 Oswald,sans-serif;letter-spacing:2px}' +
  '.mx-clock{font:600 20px/1 Inter,sans-serif;margin-top:8px;font-variant-numeric:tabular-nums}' +
  '.mx-st{margin-top:8px;font-weight:700;font-size:15px}.mx-st.lv{color:#86efac}.mx-st.lv:before{content:"";display:inline-block;width:8px;height:8px;border-radius:50%;background:#4ade80;margin-right:6px;vertical-align:1px;animation:mxP 1.4s infinite}' +
  '@keyframes mxP{50%{opacity:.25}}.mx-meta{text-align:center;color:#cbd5e1;font-size:12.5px;margin-top:12px}' +
  '.mx-tabs{position:sticky;top:0;z-index:20;display:flex;gap:4px;background:#fff;margin:14px 0;border-radius:14px;padding:5px;box-shadow:0 6px 18px rgba(10,36,99,.08);overflow-x:auto}' +
  '.mx-tabs button{flex:1;border:0;background:none;padding:11px 10px;border-radius:10px;font:700 14px Inter,sans-serif;color:var(--mut);cursor:pointer;white-space:nowrap;text-transform:uppercase;letter-spacing:.03em}' +
  '.mx-tabs button.on{background:var(--n);color:#fff}' +
  '.mx-card{background:#fff;border:1px solid var(--line);border-radius:16px;margin-bottom:14px;overflow:hidden}' +
  '.mx-card>h3{margin:0;padding:14px 16px;font:700 16px/1.2 Oswald,sans-serif;letter-spacing:.03em;text-transform:uppercase;color:var(--n);border-bottom:1px solid var(--line);display:flex;align-items:center;gap:10px}' +
  '.mx-card>h3 .r{margin-left:auto;font:700 14px Inter,sans-serif;color:#0f172a;display:flex;gap:12px;align-items:center}' +
  '.mx-card>h3 .r i{display:inline-block;width:12px;height:16px;border-radius:2px;margin-right:5px;vertical-align:-3px}' +
  '.mx-empty{padding:22px;text-align:center;color:var(--mut);font-size:14px}' +
  '.mx-ev{display:grid;grid-template-columns:1fr 64px 1fr;align-items:center;padding:12px 16px;border-bottom:1px solid #f1f5f9;gap:8px}' +
  '.mx-ev:last-child{border-bottom:0}.mx-ev .min{text-align:center;font:800 17px Oswald,sans-serif;color:var(--sky)}' +
  '.mx-ev .who{display:flex;align-items:center;gap:10px;font-size:15px;line-height:1.25}.mx-ev .who small{display:block;color:var(--mut);font-size:12.5px}' +
  '.mx-ev .who.a{flex-direction:row-reverse;text-align:right}.mx-ic{flex:none;width:28px;height:28px;display:flex;align-items:center;justify-content:center;font-size:18px}' +
  '.mx-ic .yc,.mx-ic .rc{width:13px;height:18px;border-radius:2px;background:#facc15;display:block}.mx-ic .rc{background:#dc2626}' +
  '.mx-ic .in{color:#16a34a;font-size:20px;font-weight:900}.mx-ic .out{color:#dc2626;font-size:20px;font-weight:900}' +
  '.mx-tl{list-style:none;margin:0;padding:0}.mx-tl li{display:grid;grid-template-columns:50px 30px 1fr;gap:6px;padding:11px 16px;border-bottom:1px solid #f1f5f9;font-size:14px;line-height:1.45}' +
  '.mx-tl li.key{background:#f0f9ff}.mx-tl .m{font-weight:800;color:var(--sky)}.mx-tl .t{color:var(--mut)}' +
  /* pitch */
  '.mx-pitch{position:relative;margin:14px;border-radius:14px;overflow:hidden;background:repeating-linear-gradient(0deg,#3f9a3b 0 52px,#459f40 52px 104px);padding:18px 6px 14px;border:2px solid #2f7d2c}' +
  '.mx-pitch:before{content:"";position:absolute;left:4%;right:4%;top:50%;height:2px;background:rgba(255,255,255,.55)}' +
  '.mx-pitch:after{content:"";position:absolute;left:50%;top:50%;width:110px;height:110px;margin:-55px 0 0 -55px;border:2px solid rgba(255,255,255,.55);border-radius:50%}' +
  '.mx-box{position:absolute;left:28%;right:28%;height:13%;border:2px solid rgba(255,255,255,.55)}.mx-box.t{top:-2px;border-top:0}.mx-box.b{bottom:-2px;border-bottom:0}' +
  '.mx-form{position:absolute;top:10px;left:10px;z-index:2;background:rgba(0,0,0,.65);color:#fff;font:800 15px Inter,sans-serif;padding:6px 12px;border-radius:20px}' +
  '.mx-line{position:relative;z-index:1;display:flex;justify-content:space-around;align-items:flex-start;margin:6px 0 16px}' +
  '.mx-pl{width:86px;text-align:center;color:#fff;position:relative}' +
  '.mx-face{width:56px;height:56px;margin:0 auto;border-radius:50%;background:#fff;border:2px solid #fff;overflow:hidden;position:relative;box-shadow:0 3px 8px rgba(0,0,0,.3)}' +
  '.mx-face img{width:100%;height:100%;object-fit:cover;object-position:top}.mx-face .ini{display:flex;width:100%;height:100%;align-items:center;justify-content:center;font:800 18px Oswald,sans-serif;color:var(--n);background:#e0f2fe}' +
  '.mx-no{position:absolute;left:50%;top:44px;transform:translateX(-50%);display:flex;gap:2px;z-index:2}' +
  '.mx-no b{background:#0f172a;color:#fff;font:800 12px/18px Inter,sans-serif;padding:0 6px;border-radius:9px}.mx-no .c{background:var(--sky)}' +
  '.mx-nm{display:inline-block;margin-top:12px;background:rgba(15,23,42,.88);color:#fff;font:600 12.5px/1.2 Inter,sans-serif;padding:4px 8px;border-radius:12px;max-width:100%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}' +
  '.mx-bdg{position:absolute;top:-4px;display:flex;flex-direction:column;gap:2px;align-items:center}.mx-bdg.l{left:2px}.mx-bdg.r{right:2px}' +
  '.mx-bdg .yc,.mx-bdg .rc{width:11px;height:15px;border-radius:2px;background:#facc15;box-shadow:0 1px 2px rgba(0,0,0,.4)}.mx-bdg .rc{background:#dc2626}' +
  '.mx-bdg .g{font-size:15px;line-height:1;filter:drop-shadow(0 1px 1px rgba(0,0,0,.5))}' +
  '.mx-bdg .so{background:#fff;color:#dc2626;font:800 11px/16px Inter,sans-serif;padding:0 4px;border-radius:8px;white-space:nowrap}' +
  '.mx-bdg .si{background:#fff;color:#16a34a;font:800 11px/16px Inter,sans-serif;padding:0 4px;border-radius:8px;white-space:nowrap}' +
  '.mx-bench{display:grid;grid-template-columns:1fr 1fr}.mx-bench>div{display:flex;align-items:center;gap:10px;padding:10px 14px;border-bottom:1px solid #f1f5f9;font-size:14px}' +
  '.mx-bench .f2{width:40px;height:40px;flex:none;border-radius:50%;overflow:hidden;background:#e0f2fe;display:flex;align-items:center;justify-content:center;font:800 13px Oswald,sans-serif;color:var(--n)}' +
  '.mx-bench .f2 img{width:100%;height:100%;object-fit:cover;object-position:top}.mx-bench em{font-style:normal;font:800 12px Inter,sans-serif;background:#0f172a;color:#fff;border-radius:9px;padding:1px 7px;margin-right:6px}' +
  '.mx-bench .on{color:#16a34a;font-weight:800;font-size:12.5px;display:block}' +
  '.mx-off{display:grid;grid-template-columns:1fr auto;padding:12px 16px;border-bottom:1px solid #f1f5f9;font-size:15px}.mx-off span:first-child{color:var(--n);font-weight:600}.mx-off span:last-child{color:var(--mut)}' +
  /* stats */
  '.mx-sg{padding:8px 16px 4px;text-align:center;font:700 14px Inter,sans-serif;letter-spacing:.06em;text-transform:uppercase;color:#475569;margin-top:8px}' +
  '.mx-sr{padding:10px 16px}.mx-sr .l{display:grid;grid-template-columns:auto 1fr auto;align-items:center;gap:10px;font-size:15px}' +
  '.mx-sr .l span:nth-child(2){text-align:center}.mx-sr .v{min-width:44px;text-align:center;font-weight:700;padding:5px 8px;border-radius:8px}' +
  '.mx-sr .v.win.h{background:var(--n);color:#fff}.mx-sr .v.win.a{background:var(--sky);color:#fff}.mx-sr .pct{color:var(--mut);font-size:13px;font-weight:600}' +
  '.mx-sr .bars{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:8px}.mx-sr .bars div{height:8px;border-radius:8px;background:#e2e8f0;overflow:hidden;display:flex}' +
  '.mx-sr .bars div:first-child{justify-content:flex-end}.mx-sr .bars i{display:block;height:100%;border-radius:8px;background:var(--n);transition:width .8s}.mx-sr .bars div+div i{background:var(--sky)}' +
  /* table */
  '.mx-tb{width:100%;border-collapse:collapse;font-size:14px}.mx-tb th{font-size:12px;color:var(--mut);text-transform:uppercase;padding:10px 8px;text-align:center}' +
  '.mx-tb td{padding:10px 8px;border-top:1px solid #f1f5f9;text-align:center}.mx-tb td.t{text-align:left;display:flex;align-items:center;gap:8px}.mx-tb td.t img{width:22px;height:22px;object-fit:contain}' +
  '.mx-tb tr.hl td{background:#ecfdf5;font-weight:700}.mx-tb td.pos{font-weight:800;color:var(--n)}.mx-tb td.pts{font-weight:800}' +
  '.mx-more{display:block;text-align:center;padding:12px;font-weight:700;color:var(--sky);text-decoration:none}' +
  '.mx-tk{margin-top:14px;margin-bottom:0}.mx-tkp{margin:0;position:relative}.mx-tkp img{display:block;width:100%;aspect-ratio:16/8;object-fit:cover}' +
  '.mx-tkp figcaption{position:absolute;left:0;right:0;bottom:0;padding:22px 16px 10px;background:linear-gradient(transparent,rgba(7,26,71,.85));color:#fff;font:700 14px Inter,sans-serif}.mx-tkl>div{display:flex;justify-content:space-between;align-items:center;padding:11px 16px;border-bottom:1px solid #f1f5f9;font-size:15px}' +
  '.mx-tkl small{display:block;color:var(--mut);font-size:12.5px;font-weight:500}.mx-tkl em{font-style:normal;font-weight:800;color:var(--n)}' +
  '.mx-tkb{display:block;margin:14px 16px 8px;text-align:center;background:var(--n);color:#fff!important;text-decoration:none;font-weight:800;padding:14px;border-radius:12px}' +
  '.mx-tkn{margin:0 16px 14px;color:var(--mut);font-size:12.5px;text-align:center}' +
  '.mx-nw{display:flex;gap:12px;padding:12px 14px;border-bottom:1px solid #f1f5f9;text-decoration:none;color:inherit;align-items:flex-start}.mx-nw:last-child{border-bottom:0}' +
  '.mx-nw img{width:120px;height:72px;flex:none;object-fit:cover;border-radius:10px}.mx-nw em{display:block;font-style:normal;font-size:11px;font-weight:800;color:var(--sky);text-transform:uppercase;letter-spacing:.05em}' +
  '.mx-nw b{display:block;font-size:15px;line-height:1.3;margin-top:2px;color:var(--n)}.mx-nw small{display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;color:var(--mut);font-size:13px;margin-top:4px}' +
  '@media(max-width:560px){.mx-nw img{width:92px;height:60px}}' +
  '@media(max-width:560px){.mx-ring{width:76px;height:76px}.mx-ring img{width:50px;height:50px}.mx-score .s{font-size:46px}.mx-team b{font-size:14px}.mx-pl{width:68px}.mx-face{width:48px;height:48px}.mx-no{top:37px}.mx-nm{font-size:11.5px}.mx-bench{grid-template-columns:1fr}.mx-ev{grid-template-columns:1fr 52px 1fr;padding:10px 10px}}';

  var state = {id:null, tab:'events', d:null, table:null, timer:null, tick:null, fetchedAt:0};

  /* Official tickets (EthioSport, the league's ticket site) — Bahir Dar International Stadium seat categories.
     price null = not announced here; fans see it on the ticket site. */
  var TICKETS = {url:'https://ticket.ethiosport.pro/home', photo:'/app/stadium-bahirdar.jpg', cats:[
    ['Cat.1', 'Belay Zeleke', null], ['Cat.2', 'Zimbaba', 100], ['Cat.3', '', 200], ['Premium', '', 400], ['VIP', '', 700]]};
  function ticketCard(m){
    if (m.status !== 'scheduled' || !m.home.is_us) return '';
    return '<div class="mx-card mx-tk"><h3>🎟 Tickets<span class="r" style="font-weight:600;color:#64748b;font-size:12.5px">Official · EthioSport</span></h3>' +
      '<figure class="mx-tkp"><img src="' + TICKETS.photo + '" alt="Bahir Dar International Stadium" loading="lazy"><figcaption>Bahir Dar International Stadium</figcaption></figure>' +
      '<div class="mx-tkl">' + TICKETS.cats.map(function(c){
        return '<div><span><b>' + esc(c[0]) + '</b>' + (c[1] ? '<small>' + esc(c[1]) + '</small>' : '') + '</span><em>' + (c[2] != null ? 'ETB ' + c[2] : 'See ticket site') + '</em></div>';
      }).join('') + '</div><a class="mx-tkb" href="' + TICKETS.url + '" target="_blank" rel="noopener">Buy tickets on EthioSport →</a>' +
      '<p class="mx-tkn">Prices include fees. Tickets are sold only on the official league ticket site and the EthioSport app.</p></div>';
  }

  function ring(t, pc, side, yc, rc){
    var p = pc == null ? 100 : pc;
    return '<div class="mx-team ' + side + '">' + (yc ? '<span class="mx-yc">' + yc + '</span>' : '') + (rc ? '<span class="mx-yc mx-rc">' + rc + '</span>' : '') +
      '<div class="mx-ring" style="--p:' + p + ';--c:' + (pc == null ? 'rgba(255,255,255,.35)' : side === 'h' ? '#f87171' : '#4ade80') + '"><div>' + (t.logo ? '<img src="' + esc(t.logo) + '" alt="">' : '<span class="ini">' + esc(t.short || initials(t.name)) + '</span>') + '</div></div>' +
      (pc != null ? '<div class="mx-pc">' + pc + '%</div>' : '') + '<b>' + esc(t.name) + '</b></div>';
  }
  function clockText(){
    var c = state.d && state.d.clock; if (!c) return '';
    var s = c.base * 60 + c.elapsed + Math.floor((Date.now() - state.fetchedAt) / 1000);
    var mm = Math.floor(s / 60), ss = s % 60; return mm + ':' + (ss < 10 ? '0' : '') + ss;
  }
  function count(ev, type, side){ return ev.filter(function(e){ return e.type === type && e.side === side; }).length; }

  function header(d){
    var m = d.match, st = d.stats || {}, ev = d.events || [];
    var live = /live|ht/.test(m.status), played = m.home_goals != null;
    var pos = st.possession && st.possession[0] != null ? st.possession : null;
    var status = m.status === 'ft' ? 'Full-time' : m.status === 'ht' ? 'Half-time' : live ? 'Live' : m.status === 'postponed' ? 'Postponed' :
      (m.date ? new Date(m.date + 'T00:00').toLocaleDateString('en-GB', {weekday:'short', day:'numeric', month:'short'}) : '') + (m.time ? ' · ' + m.time : '');
    return '<div class="mx-head"><div class="mx-comp">' + esc((d.season && d.season.competition) || '') + ' · Round ' + m.round + '</div>' +
      '<div class="mx-row">' + ring(m.home, pos ? +pos[0] : null, 'h', count(ev, 'yellow', 'home'), count(ev, 'red', 'home')) +
      '<div class="mx-score"><div class="s">' + (played ? m.home_goals + ' - ' + m.away_goals : 'VS') + '</div>' +
      (m.status === 'live1' || m.status === 'live2' ? '<div class="mx-clock" id="mxClock">' + clockText() + '</div>' : '') +
      '<div class="mx-st' + (live ? ' lv' : '') + '">' + esc(status) + '</div></div>' +
      ring(m.away, pos ? +pos[1] : null, 'a', count(ev, 'yellow', 'away'), count(ev, 'red', 'away')) + '</div>' +
      (m.stadium ? '<div class="mx-meta">' + esc(m.stadium) + '</div>' : '') + '</div>';
  }

  /* ---------- Events tab ---------- */
  function icon(e){
    if (e.type === 'goal' || e.type === 'penalty' || e.type === 'own_goal') return '<span class="mx-ic">⚽</span>';
    if (e.type === 'yellow') return '<span class="mx-ic"><i class="yc"></i></span>';
    if (e.type === 'red') return '<span class="mx-ic"><i class="rc"></i></span>';
    if (e.type === 'sub') return '<span class="mx-ic"><i class="in">⇅</i></span>';
    return '<span class="mx-ic">•</span>';
  }
  function evRow(e, main, sub){
    var who = '<div class="who ' + (e.side === 'away' ? 'a' : '') + '">' + icon(e) + '<div>' + main + (sub ? '<small>' + sub + '</small>' : '') + '</div></div>';
    return '<div class="mx-ev">' + (e.side === 'away' ? '<div></div>' : who) + '<div class="min">' + (e.minute != null ? e.minute + "'" : '') + '</div>' + (e.side === 'away' ? who : '<div></div>') + '</div>';
  }
  function asc(list){ return list.slice().sort(function(a, b){ return (a.minute || 0) - (b.minute || 0) || a.id - b.id; }); }
  function newsCards(d){
    var n = d.news || []; if (!n.length) return '';
    return '<div class="mx-card"><h3>Match news</h3>' + n.map(function(a){
      return '<a class="mx-nw" href="/newsDis/' + a.id + '">' + (a.thumb || a.image ? '<img src="' + esc(a.thumb || a.image) + '" alt="" loading="lazy">' : '') +
        '<span><em>' + esc(a.category_label || '') + '</em><b>' + esc(a.title) + '</b>' + (a.summary ? '<small>' + esc(a.summary) + '</small>' : '') + '</span></a>';
    }).join('') + '</div>';
  }
  function tabEvents(d){
    var ev = d.events || [], m = d.match;
    var goals = asc(ev.filter(function(e){ return /^(goal|penalty|own_goal)$/.test(e.type); }));
    var cards = asc(ev.filter(function(e){ return e.type === 'yellow' || e.type === 'red'; }));
    var subs = asc(ev.filter(function(e){ return e.type === 'sub'; }));
    var y = count(ev, 'yellow', 'home') + '-' + count(ev, 'yellow', 'away'), r = count(ev, 'red', 'home') + '-' + count(ev, 'red', 'away');
    var tl = ev.filter(function(e){ return e.type !== 'status' || e.text; });
    return newsCards(d) + '<div class="mx-card"><h3>Goals</h3>' + (goals.length ? goals.map(function(e){
        return evRow(e, '<b>' + esc(e.player || '') + '</b>', e.type === 'own_goal' ? 'Own goal' : e.type === 'penalty' ? 'Penalty' : e.assist ? 'Assist: ' + esc(e.assist) : '');
      }).join('') : '<div class="mx-empty">No goals yet.</div>') + '</div>' +
      '<div class="mx-card"><h3>Cards<span class="r"><span><i style="background:#facc15"></i>' + y + '</span><span><i style="background:#dc2626"></i>' + r + '</span></span></h3>' +
      (cards.length ? cards.map(function(e){ return evRow(e, '<b>' + esc(e.player || '') + '</b>', e.text ? esc(e.text) : ''); }).join('') : '<div class="mx-empty">No cards.</div>') + '</div>' +
      '<div class="mx-card"><h3>Substitutions</h3>' + (subs.length ? subs.map(function(e){
        return evRow(e, '<b style="color:#16a34a">▲ ' + esc(e.player || '') + '</b>', '<span style="color:#dc2626">▼ ' + esc(e.player2 || '') + '</span>');
      }).join('') : '<div class="mx-empty">No substitutions yet.</div>') + '</div>' +
      (tl.length ? '<div class="mx-card"><h3>Live commentary</h3><ul class="mx-tl">' + tl.map(function(e){
        var key = /goal|penalty|red/.test(e.type), team = e.side === 'home' ? m.home.name : e.side === 'away' ? m.away.name : '';
        var t = e.type === 'goal' || e.type === 'penalty' ? '<b>GOAL! ' + esc(e.player || '') + '</b>' + (e.type === 'penalty' ? ' (penalty)' : '') + (e.assist ? ' — assist ' + esc(e.assist) : '')
          : e.type === 'own_goal' ? '<b>Own goal</b> by ' + esc(e.player || '') : e.type === 'yellow' ? 'Yellow card — <b>' + esc(e.player || '') + '</b>'
          : e.type === 'red' ? 'Red card — <b>' + esc(e.player || '') + '</b>' : e.type === 'sub' ? 'Substitution — <b>' + esc(e.player || '') + '</b> on for ' + esc(e.player2 || '')
          : e.type === 'chance' ? 'Big chance' + (e.player ? ' — <b>' + esc(e.player) + '</b>' : '') : e.type === 'var' ? 'VAR check' : '';
        return '<li class="' + (key ? 'key' : '') + '"><span class="m">' + (e.minute != null ? e.minute + "'" : '') + '</span><span>' + ({goal:'⚽',penalty:'⚽',own_goal:'⚽',yellow:'🟨',red:'🟥',sub:'🔁',status:'⏱',comment:'💬','var':'📺',chance:'❗'}[e.type] || '') + '</span><span>' +
          t + (team && t ? ' <span class="t">· ' + esc(team) + '</span>' : '') + (e.text ? (t ? '<br>' : '') + esc(e.text) : '') + '</span></li>';
      }).join('') + '</ul></div>' : '');
  }

  /* ---------- Line-ups tab ---------- */
  function face(p){ return p.photo ? '<img src="' + esc(p.photo) + '" alt="" loading="lazy">' : '<span class="ini">' + esc(initials(p.name)) + '</span>'; }
  function tabLineups(d){
    var m = d.match, us = m.home.is_us ? 'home' : m.away.is_us ? 'away' : null, line = d.lineup || [], ev = d.events || [], st = d.stats || {};
    var off = (st.officials || {}), offRows = [['referee','Referee'],['var','VAR'],['assistant1','Assistant referee'],['assistant2','Assistant referee'],['fourth','Fourth official']]
      .filter(function(x){ return off[x[0]]; }).map(function(x){ return '<div class="mx-off"><span>' + esc(off[x[0]]) + '</span><span>' + x[1] + '</span></div>'; }).join('');
    var offCard = offRows ? '<div class="mx-card"><h3>Match officials</h3>' + offRows + '</div>' : '';
    if (!us || !line.length) return '<div class="mx-card"><div class="mx-empty">The line-up will appear here before kick-off.</div></div>' + offCard;
    var mine = ev.filter(function(e){ return e.side === us; });
    function marks(p){
      var b = [], r = [];
      mine.forEach(function(e){
        if (e.player !== p.name && e.player2 !== p.name) return;
        if ((e.type === 'goal' || e.type === 'penalty') && e.player === p.name) r.push('<span class="g" title="Goal ' + e.minute + '\'">⚽</span>');
        if (e.type === 'yellow' && e.player === p.name) b.push('<i class="yc" title="' + e.minute + '\'"></i>');
        if (e.type === 'red' && e.player === p.name) b.push('<i class="rc" title="' + e.minute + '\'"></i>');
        if (e.type === 'sub' && e.player2 === p.name) b.push('<span class="so">▼' + e.minute + '\'</span>');
        if (e.type === 'sub' && e.player === p.name) b.push('<span class="si">▲' + e.minute + '\'</span>');
      });
      return (b.length ? '<div class="mx-bdg l">' + b.join('') + '</div>' : '') + (r.length ? '<div class="mx-bdg r">' + r.join('') + '</div>' : '');
    }
    function card(p){
      return '<div class="mx-pl">' + marks(p) + '<div class="mx-face">' + face(p) + '</div><div class="mx-no"><b>' + esc(p.number) + '</b>' + (p.captain === 1 ? '<b class="c">C</b>' : '') + '</div>' +
        '<span class="mx-nm" title="' + esc(p.name) + '">' + esc(short(p.name)) + '</span></div>';
    }
    var xi = line.filter(function(p){ return p.started; }), bench = line.filter(function(p){ return !p.started; });
    var g = {GK:[], DF:[], MF:[], FW:[]};
    xi.forEach(function(p){ (g[p.position] || g.MF).push(p); });
    var rows = [g.DF, g.MF, g.FW];
    var f = st.formation && st.formation[us === 'home' ? 0 : 1], parts = f ? String(f).split('-').map(Number) : null;
    if (parts && parts.length >= 3 && parts.every(function(n){ return n > 0; }) && parts.reduce(function(a, b){ return a + b; }, 0) === xi.length - g.GK.length &&
        parts[0] === g.DF.length && parts[parts.length - 1] === g.FW.length && parts.length > 3){
      var mids = [], i = 0; parts.slice(1, -1).forEach(function(n){ mids.push(g.MF.slice(i, i + n)); i += n; });
      rows = [g.DF].concat(mids).concat([g.FW]);
    }
    var label = f || [g.DF.length, g.MF.length, g.FW.length].filter(function(n){ return n; }).join('-');
    var pitch = '<div class="mx-pitch"><span class="mx-box t"></span><span class="mx-box b"></span>' + (label ? '<span class="mx-form">' + esc(label) + '</span>' : '') +
      rows.slice().reverse().filter(function(r){ return r.length; }).map(function(r){ return '<div class="mx-line">' + r.map(card).join('') + '</div>'; }).join('') +
      '<div class="mx-line">' + g.GK.map(card).join('') + '</div></div>';
    var subsOn = {}; mine.forEach(function(e){ if (e.type === 'sub') subsOn[e.player] = e.minute; });
    var benchHtml = bench.length ? '<div class="mx-card"><h3>Substitutes</h3><div class="mx-bench">' + bench.map(function(p){
      return '<div><span class="f2">' + face(p) + '</span><span><em>' + esc(p.number) + '</em>' + esc(p.name) + (subsOn[p.name] != null ? '<span class="on">▲ ' + subsOn[p.name] + '\'</span>' : '') + '</span></div>';
    }).join('') + '</div></div>' : '';
    var team = us === 'home' ? m.home : m.away;
    return '<div class="mx-card"><h3>' + (team.logo ? '<img src="' + esc(team.logo) + '" alt="" style="width:24px;height:24px;object-fit:contain">' : '') + esc(team.name) + '</h3>' + pitch + '</div>' + benchHtml + offCard;
  }

  /* ---------- Stats tab ---------- */
  function tabStats(d){
    var st = d.stats || {}, ev = d.events || [];
    var yc = [count(ev, 'yellow', 'home'), count(ev, 'yellow', 'away')], rc = [count(ev, 'red', 'home'), count(ev, 'red', 'away')];
    function has(k){ return st[k] && (st[k][0] != null || st[k][1] != null); }
    function row(lbl, a, b, pa, pb, pct){
      a = +a || 0; b = +b || 0; var t = Math.max(a, b, 1), w = pct ? 100 : t;
      return '<div class="mx-sr"><div class="l"><span class="v h' + (a > b ? ' win' : '') + '">' + a + (pct ? '%' : '') + (pa != null ? ' <span class="pct">(' + pa + '%)</span>' : '') + '</span><span>' + lbl + '</span>' +
        '<span class="v a' + (b > a ? ' win' : '') + '">' + (pb != null ? '<span class="pct">(' + pb + '%)</span> ' : '') + b + (pct ? '%' : '') + '</span></div>' +
        '<div class="bars"><div><i style="width:' + (a / w * 100) + '%"></i></div><div><i style="width:' + (b / w * 100) + '%"></i></div></div></div>';
    }
    function group(title, items){ items = items.filter(Boolean); return items.length ? '<div class="mx-sg">' + title + '</div>' + items.join('') : ''; }
    function r(k, lbl){ return has(k) ? row(lbl, st[k][0], st[k][1]) : ''; }
    var pass = has('passes_ok') ? row('Completed passes', st.passes_ok[0], st.passes_ok[1],
      has('passes') && +st.passes[0] ? Math.round(st.passes_ok[0] / st.passes[0] * 100) : null, has('passes') && +st.passes[1] ? Math.round(st.passes_ok[1] / st.passes[1] * 100) : null) : '';
    var html = group('General', [has('possession') ? row('Ball possession', st.possession[0], st.possession[1], null, null, true) : '', r('offsides', 'Offsides'), r('corners', 'Corner kicks')]) +
      group('Attack', [r('shots', 'Total shots'), r('on_target', 'Shots on target'), r('off_target', 'Shots off target'), r('blocked', 'Shots blocked')]) +
      group('Defence', [r('tackles', 'Tackles'), r('saves', 'Saves')]) +
      group('Distribution', [r('passes', 'Passes'), pass]) +
      group('Discipline', [r('fouls', 'Fouls'), (yc[0] || yc[1] || d.match.home_goals != null) ? row('Yellow cards', yc[0], yc[1]) : '', (rc[0] || rc[1] || d.match.home_goals != null) ? row('Red cards', rc[0], rc[1]) : '']);
    var m = d.match;
    return '<div class="mx-card"><h3><span style="flex:1">' + esc(m.home.short || m.home.name) + '</span><span style="flex:1;text-align:right">' + esc(m.away.short || m.away.name) + '</span></h3>' +
      (html || '<div class="mx-empty">Statistics will appear here during the match.</div>') + '</div>';
  }

  /* ---------- Table tab ---------- */
  function tabTable(d){
    var m = d.match, t = state.table;
    if (!t) return '<div class="mx-card"><div class="mx-empty">Loading…</div></div>';
    var rows = t.rows || [];
    var women = d.season && d.season.squad === 'women';
    return '<div class="mx-card"><h3>' + esc((d.season && d.season.competition) || 'Table') + '</h3><table class="mx-tb"><thead><tr><th>#</th><th style="text-align:left">Club</th><th>MP</th><th>GD</th><th>Pts</th></tr></thead><tbody>' +
      rows.map(function(r){ var hl = r.id === m.home.id || r.id === m.away.id;
        return '<tr class="' + (hl ? 'hl' : '') + '"><td class="pos">' + r.pos + '</td><td class="t">' + (r.logo ? '<img src="' + esc(r.logo) + '" alt="">' : '') + esc(r.name) + '</td><td>' + r.p + '</td><td>' + (r.gd > 0 ? '+' : '') + r.gd + '</td><td class="pts">' + r.pts + '</td></tr>';
      }).join('') + '</tbody></table><a class="mx-more" href="' + (women ? '/fixtures/womenTable' : '/fixtures/table') + '">Full table →</a></div>';
  }

  function render(){
    var host = document.getElementById('bdkView'), d = state.d; if (!host || !d) return;
    var tabs = [['events','Events'],['lineups','Line-ups'],['stats','Stats'],['table','Table']];
    var body = state.tab === 'lineups' ? tabLineups(d) : state.tab === 'stats' ? tabStats(d) : state.tab === 'table' ? tabTable(d) : tabEvents(d);
    host.innerHTML = '<div class="mx">' + header(d) + ticketCard(d.match) + '<nav class="mx-tabs">' + tabs.map(function(t){ return '<button type="button" data-t="' + t[0] + '" class="' + (state.tab === t[0] ? 'on' : '') + '">' + t[1] + '</button>'; }).join('') + '</nav>' + body + '</div>';
    host.querySelectorAll('.mx-tabs button').forEach(function(b){ b.onclick = function(){ state.tab = b.getAttribute('data-t'); if (state.tab === 'table') loadTable(); render(); }; });
    var m = d.match; document.title = m.home.name + ' ' + (m.home_goals != null ? m.home_goals + '-' + m.away_goals : 'v') + ' ' + m.away.name + ' | Match Centre';
  }
  function loadTable(){
    var d = state.d; if (!d) return;
    var sq = (d.season && d.season.squad) || 'men';
    api('standings&squad=' + sq).then(function(t){ state.table = t; if (state.tab === 'table') render(); }).catch(function(){});
  }
  function load(){
    var id = state.id;
    api('match&id=' + encodeURIComponent(id)).then(function(d){
      if (id !== state.id) return;
      if (!d || !d.match){ var h = document.getElementById('bdkView'); if (h) h.innerHTML = '<div class="mx"><div class="mx-card"><div class="mx-empty">Match not found.</div></div></div>'; return; }
      state.d = d; state.fetchedAt = Date.now(); render();
      if (state.tab === 'table') loadTable();
      clearTimeout(state.timer);
      if (/live|ht/.test(d.match.status)) state.timer = setTimeout(function(){ if (location.pathname.indexOf('/match-centre/') === 0) load(); }, 15000);
    }).catch(function(){});
  }

  function hostEl(){
    var v = document.getElementById('bdkView');
    if (!v){ var root = document.getElementById('root'); if (!root) return null; v = document.createElement('div'); v.id = 'bdkView'; v.className = 'bdk'; root.parentNode.insertBefore(v, root.nextSibling); }
    return v;
  }
  window.bdkMatchCentre = function(id, tries){
    var host = hostEl();
    if (!host){ if ((tries || 0) < 40) setTimeout(function(){ window.bdkMatchCentre(id, (tries || 0) + 1); }, 150); return; }
    document.documentElement.classList.add('bdk-custom');
    document.documentElement.classList.add('mx-on');
    if (!document.getElementById('mxCss')){ var s = document.createElement('style'); s.id = 'mxCss'; s.textContent = CSS; document.head.appendChild(s); }
    if (state.id !== String(id)){ state.id = String(id); state.tab = 'events'; state.d = null; state.table = null; }
    host.innerHTML = '<div class="mx"><div class="mx-card"><div class="mx-empty">Loading…</div></div></div>';
    clearInterval(state.tick);
    state.tick = setInterval(function(){
      if (location.pathname.indexOf('/match-centre/') !== 0){ document.documentElement.classList.remove('mx-on'); clearInterval(state.tick); clearTimeout(state.timer); return; }
      var c = document.getElementById('mxClock'); if (c) c.textContent = clockText();
    }, 1000);
    load();
  };
})();
