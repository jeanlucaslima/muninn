import Foundation

// The page's stylesheet and script. Colours are the dark palette of docs/brand.md and nothing
// else: bone on ink, surface and border for structure, ember for attention, and the eye, the
// only red, for the next step. The two looks change type, corners, line drawing and motion.
extension Page {
    static let css = #"""
    :root{--ink:#171716;--surface:#232321;--border:#373735;--bone:#E9E4D8;--eye:#D93D22;--ember:#D9922D;
      --b1:rgba(233,228,216,.76);--b2:rgba(233,228,216,.52);--b3:rgba(233,228,216,.25);--b4:rgba(233,228,216,.085)}
    html[data-look=forge]{--font:"DIN Alternate","Avenir Next Condensed","Helvetica Neue",Arial,sans-serif;
      --display:"DIN Condensed","Avenir Next Condensed","Arial Narrow",sans-serif;--dw:700;--ds:1;--dt:.01em;
      --radius:0px;--line:2px;--rule:var(--border);--edge:1.7px;--mark:3.4px;--join:miter;--hitr:0px;
      --dur:.2s;--ease:steps(5,end);--panel:var(--surface);--glow:none;
      --hatch:repeating-linear-gradient(135deg,var(--b4) 0 1px,transparent 1px 8px)}
    html[data-look=aether]{--font:"Avenir Next","Helvetica Neue",Arial,sans-serif;
      --display:"Futura","Avenir Next","Helvetica Neue",sans-serif;--dw:500;--ds:.8;--dt:.07em;
      --radius:18px;--line:1px;--rule:rgba(233,228,216,.13);--edge:1.1px;--mark:2.1px;--join:round;--hitr:21px;
      --dur:.5s;--ease:cubic-bezier(.16,.8,.2,1);--panel:rgba(35,35,33,.62);
      --glow:drop-shadow(0 0 5px rgba(233,228,216,.5));--hatch:none}
    *{box-sizing:border-box;scrollbar-width:thin;scrollbar-color:var(--border) transparent}
    [hidden]{display:none!important}
    html{background:var(--ink);color:var(--bone);font:15px/1.45 var(--font);-webkit-font-smoothing:antialiased}
    body{margin:0;background:var(--ink)}
    html[data-look=aether] body{background:radial-gradient(120% 90% at 80% 0%,var(--surface),var(--ink) 60%)}
    a{color:inherit;text-decoration:none}
    a:hover{text-decoration:underline;text-underline-offset:3px}
    :focus-visible{outline:2px solid var(--bone);outline-offset:2px}
    p{margin:0 0 6px}
    ul,ol{margin:0;padding:0;list-style:none}
    button{font:inherit}
    kbd{font:600 11px var(--font);border:1px solid var(--b3);border-radius:calc(var(--radius)/3);padding:1px 5px;color:var(--b1)}
    h2{font:var(--dw) calc(24px*var(--ds))/1.1 var(--display);letter-spacing:var(--dt);margin:20px 0 6px}
    h3{font:600 14px/1.3 var(--font);margin:0 0 3px}
    .id{font-weight:600;color:var(--b2);margin-right:.45em;white-space:nowrap}
    .warn{color:var(--ember)}
    .dim{color:var(--b2);font-weight:400}
    .count{color:var(--b2);font:400 13px var(--font);letter-spacing:0;margin-left:.4em}
    .crumb,.sub{color:var(--b2);font-size:13px}
    .gives{color:var(--b1)}
    .you{color:var(--ember)}
    .top,.next,.f,.copy,.badge,.keys-card,#toast,pre,code.line,.looks,.looks button,#q,#keysbtn,#clear,.rail{
      transition:border-radius var(--dur) var(--ease),border-color var(--dur) var(--ease),background-color var(--dur) var(--ease),color var(--dur) var(--ease),box-shadow var(--dur) var(--ease)}

    /* Marks: the same shapes everywhere a step is drawn. */
    .mk{width:1.5em;height:1.5em;vertical-align:-.4em;margin-right:.3em;flex:none;overflow:visible}
    .mk-eye{width:2.05em}
    .m,.m-extra,.eye-lid,.edge,.hit,.num{transition:stroke var(--dur) var(--ease),fill var(--dur) var(--ease),stroke-width var(--dur) var(--ease),opacity var(--dur) var(--ease)}
    .m{stroke-linejoin:var(--join)}
    .m-done{fill:var(--b2)}
    .m-cut{fill:none;stroke:var(--ink);stroke-width:2.3px;stroke-linecap:round;stroke-linejoin:round}
    .m-ready{fill:var(--ink);stroke:var(--bone);stroke-width:var(--mark);filter:var(--glow)}
    .m-queued{fill:none;stroke:var(--b2);stroke-width:1.4px;stroke-dasharray:2.6 2.6}
    .m-you{fill:var(--ember);stroke:var(--ember);stroke-width:1.5px;filter:var(--glow)}
    .m-decision{fill:var(--ink);stroke:var(--ember);stroke-width:var(--mark);filter:var(--glow)}
    .m-extra{fill:none;stroke:var(--b1);stroke-width:1.7px;stroke-dasharray:.1 4.35;stroke-linecap:round}
    .eye-lid{fill:var(--ink);stroke:var(--eye);stroke-width:2.3px}
    .eye-pupil{fill:var(--eye);stroke:var(--ink);stroke-width:1.4px}

    /* Header */
    .top{display:flex;align-items:center;gap:8px 22px;padding:9px 18px;border-bottom:var(--line) solid var(--rule);flex-wrap:wrap}
    .brand{margin:0;font:var(--dw) calc(32px*var(--ds))/1 var(--display);letter-spacing:var(--dt)}
    .brand span{color:var(--b2)}
    .progress{display:flex;align-items:center;gap:10px}
    .progress b{font:var(--dw) calc(42px*var(--ds))/1 var(--display)}
    .progress span{color:var(--b2);font-size:12.5px;line-height:1.15;max-width:5.5em}
    .strip{height:18px;width:auto;max-width:40vw;overflow:visible}
    .sd{fill:var(--bone)}
    .st0{fill:none;stroke:var(--b2);stroke-width:1px}
    .meta{margin-left:auto;text-align:right;font-size:12px;color:var(--b2);max-width:46ch}
    .meta p{margin:0}
    .looks{display:flex;border:var(--line) solid var(--b3);border-radius:var(--radius);overflow:hidden}
    .looks button{background:none;border:0;cursor:pointer;padding:5px 13px;font-size:13px;color:var(--b1)}
    .looks button[aria-pressed=true]{background:var(--bone);color:var(--ink);font-weight:600}
    #keysbtn,#clear{background:none;border:var(--line) solid var(--b3);color:var(--b1);padding:4px 10px;border-radius:var(--radius);cursor:pointer;font-size:13px}

    /* Next: the only place the eye's red is used. */
    .rail{padding:14px;background-image:var(--hatch)}
    .next{position:relative;border:var(--line) solid var(--rule);border-left:5px solid var(--eye);background:var(--panel);padding:13px 15px 15px;border-radius:var(--radius)}
    html[data-look=aether] .next{border:1px solid var(--eye);box-shadow:0 0 34px rgba(217,61,34,.16)}
    .next .label{font:var(--dw) calc(21px*var(--ds))/1 var(--display);letter-spacing:var(--dt);margin:0 0 8px;display:flex;align-items:center}
    .next h2{font-size:calc(35px*var(--ds));line-height:1.04;margin:0 0 6px}
    .next h2 .id{display:block;font:600 14px var(--font);letter-spacing:0;margin-bottom:2px}
    .next .gives{font-size:16px;color:var(--bone);margin:8px 0}
    .start{border-top:1px solid var(--rule);margin-top:10px;padding-top:9px;color:var(--b1);font-size:13.5px}
    .start ol{list-style:decimal;padding-left:19px}
    code{font:inherit;color:var(--bone)}
    code.line{display:block;margin-top:5px;padding:7px 9px;background:var(--ink);border:1px solid var(--rule);border-radius:calc(var(--radius)/2);user-select:all;-webkit-user-select:all;overflow-wrap:anywhere}
    .copies{display:flex;flex-wrap:wrap;gap:6px;margin-top:11px}
    .copy{background:none;color:var(--bone);border:var(--line) solid var(--b2);padding:5px 11px;border-radius:var(--radius);cursor:pointer;font-size:13px;font-weight:600}
    .copy[data-kind=start]{background:var(--bone);color:var(--ink);border-color:var(--bone)}
    .copy:hover{border-color:var(--bone)}
    .copy.ok{outline:2px solid var(--bone);outline-offset:2px}

    /* Needs you */
    .needs h3{font:var(--dw) calc(19px*var(--ds))/1.1 var(--display);letter-spacing:var(--dt);margin:16px 0 1px}
    .needs li{display:grid;grid-template-columns:50px minmax(0,1fr);gap:9px}
    .wait b{display:block;font:var(--dw) calc(31px*var(--ds))/1 var(--display)}
    .wait.w0 b{color:var(--b3)}
    .ticks{display:flex;flex-wrap:wrap;gap:2px;margin-top:3px}
    .ticks i{width:5px;height:10px;background:var(--ember);border-radius:calc(var(--radius)/9)}

    /* Rows */
    .step{padding:7px 4px;border-top:1px solid var(--rule)}
    .step.off{display:none}
    .step.cur{background:var(--b4)}
    .step a{font-weight:500}
    .step.s-done a{color:var(--b2)}
    .step.s-queued a{color:var(--b1)}
    .why{color:var(--b2);font-size:12.5px;margin:2px 0 0}
    .badge{display:inline-block;font-size:11px;line-height:1;padding:3px 7px;border-radius:99px;border:1px solid var(--b3);color:var(--b1);margin-left:7px;white-space:nowrap;vertical-align:.1em}
    html[data-look=forge] .badge{border-radius:0}
    .b-ready{border-color:var(--bone);color:var(--bone)}
    .b-you{border-color:var(--ember);color:var(--ember)}
    .b-done{color:var(--b2)}
    .b-diff{border-style:dashed;border-color:var(--ember);color:var(--ember)}
    .none{color:var(--b2);font-size:13px;padding:6px 0}

    /* Filters; the state buttons are the legend. */
    .tools{display:flex;flex-wrap:wrap;gap:7px 14px;align-items:center;padding:8px 14px;border-bottom:var(--line) solid var(--rule)}
    .fset{display:inline-flex;gap:4px;flex-wrap:wrap}
    #q{background:var(--ink);border:var(--line) solid var(--b3);color:var(--bone);padding:4px 9px;border-radius:var(--radius);font:inherit;font-size:13px;width:150px}
    .f{display:inline-flex;align-items:center;background:none;border:var(--line) solid var(--b3);color:var(--b1);padding:2px 9px 2px 7px;border-radius:var(--radius);cursor:pointer;font-size:13px;white-space:nowrap}
    .f:hover{border-color:var(--b1);text-decoration:none}
    .f[aria-pressed=true]{border-color:var(--bone);color:var(--bone);background:var(--b3);box-shadow:inset 0 -3px 0 var(--bone)}
    #shown{color:var(--b2);font-size:12.5px;margin-left:auto}

    /* The map */
    .map{position:relative;padding:4px 10px 0}
    .plan{display:block;width:100%;height:auto;max-height:56vh}
    .lane-bg{fill:transparent}
    .lane.parked .lane-bg{fill:rgba(233,228,216,.035)}
    .lane-rule{stroke:var(--rule);stroke-width:1px;fill:none}
    html[data-look=aether] .lane-rule{stroke-dasharray:1 7;stroke-linecap:round;stroke:var(--b3)}
    .lane-id{font:var(--dw) calc(27px*var(--ds)) var(--display);letter-spacing:var(--dt);fill:var(--bone)}
    .lane.parked .lane-id{fill:var(--b2)}
    .lane-name{font:11.5px var(--font);fill:var(--b2)}
    .lane-count{font:var(--dw) calc(19px*var(--ds)) var(--display);fill:var(--b1);text-anchor:end}
    .lane{transition:opacity var(--dur) var(--ease)}
    .lane.off{opacity:.22}
    .edge{fill:none;stroke:var(--b2);stroke-width:var(--edge);stroke-linejoin:var(--join);stroke-linecap:round}
    .e-met{stroke:var(--b3);stroke-dasharray:2 4}
    .edge.off{opacity:.03}
    .node{cursor:pointer;transition:opacity var(--dur) var(--ease)}
    .node:focus{outline:none}
    .hit{fill:transparent;stroke:transparent;stroke-width:1.5px;rx:var(--hitr)}
    .node:hover .hit,.node.pin .hit{stroke:var(--b2)}
    .node.sel .hit{stroke:var(--bone);fill:var(--b4)}
    .node:focus-visible .hit{stroke:var(--bone);stroke-dasharray:5 3}
    .num{font:600 11px var(--font);fill:var(--b2);text-anchor:middle}
    .node.lit .num,.node.sel .num,.node:hover .num{fill:var(--bone)}
    .node.off{opacity:.05;pointer-events:none}
    .plan.chain .node:not(.lit){opacity:.17}
    .plan.chain .edge:not(.lit){opacity:.06}
    .plan.chain .edge.lit{stroke:var(--bone);stroke-width:calc(var(--edge)*1.8);stroke-dasharray:none}
    .empty{position:absolute;inset:0 0 0 18%;display:flex;align-items:center;justify-content:center;margin:0;pointer-events:none;
      font:var(--dw) calc(30px*var(--ds)) var(--display);letter-spacing:var(--dt)}

    /* Track lists and the open step */
    .lists{padding:0 16px 30px;display:grid;grid-template-columns:repeat(auto-fit,minmax(270px,1fr));gap:0 28px;align-content:start}
    .lists h2{grid-column:1/-1;margin-top:12px}
    .track{margin:0 0 18px;min-width:0}
    details.track{grid-column:1/-1}
    .track h3{font:var(--dw) calc(19px*var(--ds))/1.1 var(--display);letter-spacing:var(--dt)}
    details.track{border-top:1px solid var(--rule);padding:8px 0;margin:0}
    summary{cursor:pointer;font:var(--dw) calc(19px*var(--ds))/1.1 var(--display);letter-spacing:var(--dt);color:var(--b1)}
    .pane{position:relative;padding:14px 18px 40px}
    .detail{display:none}
    html:not(.js) .detail:target{display:block}
    html:not(.js) .pane{display:block}
    .detail.on{display:block;columns:3 300px;column-gap:30px;padding-top:22px;animation:rise var(--dur) var(--ease)}
    @keyframes rise{from{opacity:0;transform:translateY(10px)}to{opacity:1;transform:none}}
    .blk{break-inside:avoid;margin:0 0 15px}
    .blk h3{color:var(--b2);font-size:12.5px;margin-bottom:4px}
    .detail h2{font-size:calc(29px*var(--ds));margin:0 0 6px}
    .detail li{padding:2px 0}
    .detail .start{border-top:0;margin-top:0;padding-top:0}
    .done-on{color:var(--b1)}
    .out{text-decoration:underline;text-underline-offset:3px}
    .close{position:absolute;top:8px;right:16px;font-size:12.5px;color:var(--b2);z-index:1}
    pre{white-space:pre-wrap;overflow-wrap:anywhere;font:12.5px/1.5 ui-monospace,"SF Mono",Menlo,monospace;background:var(--ink);border:1px solid var(--rule);border-radius:calc(var(--radius)/2);padding:10px;margin:0;color:var(--b1);max-height:250px;overflow:auto}

    /* Copy confirmation and the list of keys */
    #toast{position:fixed;left:50%;bottom:22px;transform:translate(-50%,16px);opacity:0;pointer-events:none;z-index:9;max-width:min(92vw,720px);
      background:var(--bone);color:var(--ink);padding:9px 15px;border-radius:var(--radius);font-weight:600;
      transition:opacity var(--dur) var(--ease),transform var(--dur) var(--ease),border-radius var(--dur) var(--ease)}
    #toast.show{opacity:1;transform:translate(-50%,0)}
    #toast span{display:block;font-weight:400;font-size:12.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;opacity:.75}
    #keys{position:fixed;inset:0;z-index:8;background:rgba(23,23,22,.82);display:flex;align-items:center;justify-content:center;padding:20px}
    .keys-card{background:var(--surface);border:var(--line) solid var(--b3);border-radius:var(--radius);padding:8px 26px 22px;max-height:92vh;overflow:auto}
    .keys-card dl{display:grid;grid-template-columns:auto 1fr;gap:7px 18px;margin:0}
    .keys-card dt{white-space:nowrap}
    .keys-card dd{margin:0;color:var(--b1)}

    @media (min-width:1000px){
      html,body{height:100%}
      body{display:flex;flex-direction:column;overflow:hidden}
      .app{display:grid;grid-template-columns:minmax(300px,24vw) minmax(0,1fr);flex:1;min-height:0}
      .rail{overflow-y:auto;border-right:var(--line) solid var(--rule)}
      .main{display:flex;flex-direction:column;min-height:0;min-width:0}
      .tracks{display:flex;flex-direction:column;flex:1;min-height:0}
      .lists{flex:1;min-height:0;overflow-y:auto}
      .pane{display:none;flex:1;min-height:0;overflow-y:auto;border-top:var(--line) solid var(--rule)}
      .main.open .tracks{flex:none}
      .main.open .lists{display:none}
      .main.open .pane{display:block}
    }
    @media (max-width:999px){
      /* The map stays near the top: Next, then the map, then Needs you. */
      .app{display:flex;flex-direction:column}
      .rail{display:contents}
      .next{order:1;margin:12px}
      .main{order:2}
      .needs{order:3;margin:0 12px 40px}
      .meta{display:none}
      .strip{max-width:52vw}
      .pane{display:none;position:fixed;inset:0;z-index:6;background:var(--ink);overflow-y:auto;padding:16px 16px 60px}
      .main.open .pane{display:block}
      .detail.on{columns:1}
      .plan{max-height:none}
      #shown{margin-left:0}
    }
    @media (prefers-reduced-motion:reduce){
      *,*::before,*::after{transition:none!important;animation:none!important}
    }

    """#

    /// Runs before the page paints, so a remembered look doesn't flash in.
    static let earlyScript = #"""
    document.documentElement.className = 'js';
    try { if (localStorage.getItem('muninn-board-look') === 'aether') document.documentElement.setAttribute('data-look', 'aether'); } catch (e) {}

    """#

    static let script = #"""
    (function () {
      'use strict';
      var root = document.documentElement;
      function one(sel, ctx) { return (ctx || document).querySelector(sel); }
      function all(sel, ctx) { return Array.prototype.slice.call((ctx || document).querySelectorAll(sel)); }
      var still = window.matchMedia('(prefers-reduced-motion: reduce)');
      var svg = one('.plan'), main = one('.main'), toastBox = one('#toast'), keys = one('#keys'), query = one('#q');
      var nodes = all('.node'), edges = all('.edge'), byId = {}, before = {}, after = {};
      nodes.forEach(function (n) {
        var id = n.getAttribute('data-id'), deps = n.getAttribute('data-deps');
        byId[id] = n; before[id] = deps ? deps.split(' ') : []; after[id] = after[id] || [];
      });
      nodes.forEach(function (n) {
        var id = n.getAttribute('data-id');
        before[id].forEach(function (d) { (after[d] = after[d] || []).push(id); });
      });
      function reach(id, graph, found) {
        (graph[id] || []).forEach(function (x) { if (!found[x]) { found[x] = 1; reach(x, graph, found); } });
        return found;
      }

      // Selecting and pointing: light the chain behind and ahead of a step, dim the rest.
      var selected = null, pointed = null;
      function light() {
        var id = pointed || selected;
        var up = id ? reach(id, before, {}) : {}, down = id ? reach(id, after, {}) : {};
        svg.classList.toggle('chain', !!id);
        nodes.forEach(function (n) {
          var k = n.getAttribute('data-id');
          n.classList.toggle('lit', !!id && (k === id || !!up[k] || !!down[k]));
          n.classList.toggle('pin', k === id);
          n.classList.toggle('sel', k === selected);
        });
        edges.forEach(function (e) {
          var f = e.getAttribute('data-from'), t = e.getAttribute('data-to');
          var behind = (f === id || up[f]) && (t === id || up[t]);
          var ahead = (f === id || down[f]) && (t === id || down[t]);
          e.classList.toggle('lit', !!id && !!(behind || ahead));
        });
      }
      function select(id, keepAddress) {
        if (!id || !byId[id]) id = null;
        selected = id;
        all('.detail.on').forEach(function (d) { d.classList.remove('on'); });
        var detail = id && document.getElementById('d-' + id);
        if (detail) detail.classList.add('on');
        main.classList.toggle('open', !!detail);
        all('.step.cur').forEach(function (r) { r.classList.remove('cur'); });
        if (id) all('.step').forEach(function (r) { if (r.getAttribute('data-id') === id) r.classList.add('cur'); });
        if (!keepAddress) {
          try { history.replaceState(null, '', id ? '#d-' + id : '#'); } catch (e) { location.hash = id ? 'd-' + id : ''; }
        }
        light();
      }
      function fromAddress() {
        var m = /^#d-(.+)$/.exec(location.hash);
        select(m ? decodeURIComponent(m[1]) : null, true);
      }
      document.addEventListener('click', function (ev) {
        var link = ev.target.closest ? ev.target.closest('a') : null;
        if (!link) return;
        var href = link.getAttribute('href') || '';
        if (href === '#-') { ev.preventDefault(); select(null); return; }
        var m = /^#d-(.+)$/.exec(href);
        if (m) { ev.preventDefault(); select(m[1]); }
      });
      window.addEventListener('hashchange', fromAddress);
      function point(id) { if (id !== pointed) { pointed = id; light(); } }
      document.addEventListener('pointerover', function (ev) {
        var el = ev.target.closest ? ev.target.closest('.st') : null;
        point(el ? el.getAttribute('data-id') : null);
      });
      document.addEventListener('focusin', function (ev) {
        var el = ev.target.closest ? ev.target.closest('.node') : null;
        point(el ? el.getAttribute('data-id') : null);
      });

      // Filters narrow the map and the lists together.
      var filter = { tracks: {}, states: {}, needs: false, extra: false, text: '' };
      function any(set) { for (var k in set) { if (set[k]) return true; } return false; }
      function apply() {
        var byTrack = any(filter.tracks), byState = any(filter.states), off = {}, shown = 0;
        nodes.forEach(function (n) {
          var ok = (!byTrack || filter.tracks[n.getAttribute('data-track')]) &&
            (!byState || filter.states[n.getAttribute('data-state')]) &&
            (!filter.needs || n.getAttribute('data-needs') === '1') &&
            (!filter.extra || n.getAttribute('data-extra') !== '1') &&
            (!filter.text || n.getAttribute('data-text').indexOf(filter.text) >= 0);
          off[n.getAttribute('data-id')] = !ok;
          if (ok) shown++;
        });
        all('.st').forEach(function (el) { el.classList.toggle('off', !!off[el.getAttribute('data-id')]); });
        edges.forEach(function (e) { e.classList.toggle('off', !!(off[e.getAttribute('data-from')] || off[e.getAttribute('data-to')])); });
        all('.lane').forEach(function (lane) {
          var track = lane.getAttribute('data-track');
          lane.classList.toggle('off', !nodes.some(function (n) { return n.getAttribute('data-track') === track && !off[n.getAttribute('data-id')]; }));
        });
        all('.fgroup').forEach(function (group) {
          var rows = all('.st', group), none = one('.none', group);
          if (none) none.hidden = !(rows.length && rows.every(function (r) { return r.classList.contains('off'); }));
        });
        one('#shown').textContent = shown + ' of ' + nodes.length + ' steps';
        one('.map .empty').hidden = shown > 0;
        one('#clear').hidden = !(byTrack || byState || filter.needs || filter.extra || filter.text);
      }
      all('.f').forEach(function (b) {
        if (b.tagName !== 'BUTTON') return;
        b.addEventListener('click', function () {
          var on = b.getAttribute('aria-pressed') !== 'true';
          b.setAttribute('aria-pressed', on ? 'true' : 'false');
          if (b.hasAttribute('data-track')) filter.tracks[b.getAttribute('data-track')] = on;
          else if (b.hasAttribute('data-state')) filter.states[b.getAttribute('data-state')] = on;
          else filter[b.getAttribute('data-toggle')] = on;
          apply();
        });
      });
      query.addEventListener('input', function () { filter.text = query.value.trim().toLowerCase(); apply(); });
      function clearFilters() {
        filter = { tracks: {}, states: {}, needs: false, extra: false, text: '' };
        all('.f[aria-pressed]').forEach(function (b) { b.setAttribute('aria-pressed', 'false'); });
        query.value = '';
        apply();
      }
      one('#clear').addEventListener('click', clearFilters);

      // Copy. execCommand works from a file:// page inside a click or a key press; the
      // asynchronous clipboard is the fallback.
      function copyText(text) {
        var held = document.activeElement, area = document.createElement('textarea'), ok = false;
        area.value = text;
        area.setAttribute('readonly', '');
        area.style.cssText = 'position:fixed;left:-9999px;top:0;opacity:0';
        document.body.appendChild(area);
        area.select();
        try { ok = document.execCommand('copy'); } catch (e) { ok = false; }
        document.body.removeChild(area);
        if (held && held.focus) held.focus();
        if (ok) return Promise.resolve(true);
        if (navigator.clipboard && navigator.clipboard.writeText) {
          return navigator.clipboard.writeText(text).then(function () { return true; }, function () { return false; });
        }
        return Promise.resolve(false);
      }
      var toastTimer = null;
      function toast(message, detail) {
        toastBox.textContent = message;
        if (detail) { var line = document.createElement('span'); line.textContent = detail; toastBox.appendChild(line); }
        toastBox.classList.add('show');
        clearTimeout(toastTimer);
        toastTimer = setTimeout(function () { toastBox.classList.remove('show'); }, 2600);
      }
      function copyFrom(button) {
        var text = button.getAttribute('data-copy'), what = button.getAttribute('data-what');
        copyText(text).then(function (ok) {
          if (!ok) { toast('Could not copy ' + what + '.', 'Select the text on the page and copy it by hand.'); return; }
          toast('Copied ' + what, text.replace(/\s+/g, ' '));
          if (!button.getAttribute('data-label')) button.setAttribute('data-label', button.textContent);
          button.textContent = 'Copied';
          button.classList.add('ok');
          clearTimeout(button.timer);
          button.timer = setTimeout(function () { button.textContent = button.getAttribute('data-label'); button.classList.remove('ok'); }, 1600);
        });
      }
      document.addEventListener('click', function (ev) {
        var button = ev.target.closest ? ev.target.closest('button.copy') : null;
        if (button) copyFrom(button);
      });

      // Looks. The lines are redrawn in the new look's geometry and drawn in.
      function setLook(name, animate) {
        if (name !== 'aether') name = 'forge';
        root.setAttribute('data-look', name);
        try { localStorage.setItem('muninn-board-look', name); } catch (e) {}
        all('.looks button').forEach(function (b) { b.setAttribute('aria-pressed', b.getAttribute('data-look') === name ? 'true' : 'false'); });
        edges.forEach(function (e) {
          e.setAttribute('d', e.getAttribute('data-' + name));
          if (!animate || still.matches || !e.animate || !e.getTotalLength) return;
          var length = e.getTotalLength();
          e.style.strokeDasharray = length + ' ' + length;
          var drawn = e.animate([{ strokeDashoffset: length }, { strokeDashoffset: 0 }],
            { duration: name === 'forge' ? 260 : 640, easing: name === 'forge' ? 'steps(6, end)' : 'cubic-bezier(.16,.8,.2,1)' });
          drawn.onfinish = drawn.oncancel = function () { e.style.strokeDasharray = ''; };
        });
      }
      all('.looks button').forEach(function (b) { b.addEventListener('click', function () { setLook(b.getAttribute('data-look'), true); }); });

      // Keys.
      function current() {
        var a = document.activeElement;
        if (a && a.classList && a.classList.contains('node')) return a.getAttribute('data-id');
        return selected || document.body.getAttribute('data-next') || null;
      }
      function move(dx, dy) {
        var seen = nodes.filter(function (n) { return !n.classList.contains('off'); });
        if (!seen.length) return;
        var a = document.activeElement, from = a && a.classList && a.classList.contains('node') ? a : null;
        if (!from) {
          var start = byId[selected] || byId[document.body.getAttribute('data-next')] || seen[0];
          if (start.classList.contains('off')) start = seen[0];
          start.focus();
          return;
        }
        var lane = +from.getAttribute('data-lane'), col = +from.getAttribute('data-col'), best = null, least = Infinity;
        seen.forEach(function (n) {
          var l = +n.getAttribute('data-lane'), c = +n.getAttribute('data-col'), cost;
          if (dx) { if (l !== lane || (c - col) * dx <= 0) return; cost = Math.abs(c - col); }
          else { if ((l - lane) * dy <= 0) return; cost = Math.abs(l - lane) * 100 + Math.abs(c - col); }
          if (cost < least) { least = cost; best = n; }
        });
        if (best) best.focus();
      }
      function keyCopy(kind, name) {
        var id = current();
        var detail = id ? document.getElementById('d-' + id) : null;
        var button = detail ? one('button.copy[data-kind="' + kind + '"]', detail) : null;
        // With no goal or prompt written, the start button holds the request for them.
        if (!button && detail && (kind === 'goal' || kind === 'prompt')) button = one('button.copy[data-request]', detail);
        if (button) copyFrom(button);
        else toast(id ? id + ' has no ' + name + ' to copy.' : 'No step is selected.');
      }
      function press(sel) { var b = one(sel); if (b) b.click(); }
      one('#keysbtn').addEventListener('click', function () { keys.hidden = !keys.hidden; });
      keys.addEventListener('click', function (ev) { if (ev.target === keys) keys.hidden = true; });
      document.addEventListener('keydown', function (ev) {
        if (ev.metaKey || ev.ctrlKey || ev.altKey) return;
        var a = document.activeElement, typing = a && /^(INPUT|TEXTAREA)$/.test(a.tagName), k = ev.key;
        if (k === 'Escape') {
          if (!keys.hidden) keys.hidden = true;
          else if (typing) a.blur();
          else if (selected) select(null);
          return;
        }
        if (typing) return;
        var handled = true;
        switch (k) {
          case '?': keys.hidden = !keys.hidden; break;
          case '/': query.focus(); query.select(); break;
          case 'ArrowRight': case 'l': move(1, 0); break;
          case 'ArrowLeft': case 'h': move(-1, 0); break;
          case 'ArrowDown': case 'j': move(0, 1); break;
          case 'ArrowUp': case 'k': move(0, -1); break;
          case 'n':
            var next = byId[document.body.getAttribute('data-next')];
            if (next) { next.focus(); select(next.getAttribute('data-id')); } else toast('Nothing is ready.');
            break;
          case 's': keyCopy('start', 'start line'); break;
          case 'g': keyCopy('goal', '/goal command'); break;
          case 'p': keyCopy('prompt', 'prompt'); break;
          case 'i': keyCopy('id', 'id'); break;
          case 'e': keyCopy('evidence', 'evidence path'); break;
          case 'y': press('.f[data-toggle="needs"]'); break;
          case 'x': press('.f[data-toggle="extra"]'); break;
          case 'c': clearFilters(); break;
          case 'v': setLook(root.getAttribute('data-look') === 'forge' ? 'aether' : 'forge', true); break;
          default: handled = false;
        }
        if (handled) ev.preventDefault();
      });

      setLook(root.getAttribute('data-look'), false);
      fromAddress();
      apply();
    })();

    """#
}
