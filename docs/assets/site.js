/* moonecs site runtime: theme, language, overlay scrollbar, input rules,
   the UML workbench views and the live engine panel. */

(function () {
  'use strict';

  const THEME_KEY = 'mecs.theme';
  const TZ_KEY = 'mecs.tz';
  const LANG_KEY = 'mecs.lang';

  const I18N = {
    en: {
      theme: 'Theme', themeHint: 'Follows the system until you pick one. Scheduled uses 07:00–19:00 in the selected time zone.',
      system: 'System', light: 'Light', dark: 'Dark', scheduled: 'Scheduled',
      timezone: 'Time zone', themeBtn: 'Theme', langBtn: '中文', copy: 'Copy', copied: 'Copied',
    },
    zh: {
      theme: '主题', themeHint: '未手动选择前跟随系统；计划模式按所选时区 07:00–19:00 为浅色。',
      system: '跟随系统', light: '浅色', dark: '深色', scheduled: '计划时段',
      timezone: '时区', themeBtn: '主题', langBtn: 'EN', copy: '复制', copied: '已复制',
    },
  };

  function stored(key, fallback) {
    try { const v = sessionStorage.getItem(key); return v === null ? fallback : v; } catch (e) { return fallback; }
  }
  function store(key, value) {
    try { sessionStorage.setItem(key, value); } catch (e) { /* private mode */ }
  }

  let lang = stored(LANG_KEY, null) || ((((navigator.languages && navigator.languages[0]) || navigator.language || 'en').toLowerCase().startsWith('zh')) ? 'zh' : 'en');
  let themePref = stored(THEME_KEY, 'system');
  try {
    const nav = performance.getEntriesByType('navigation')[0];
    if (nav && nav.type === 'reload') { sessionStorage.removeItem(THEME_KEY); themePref = 'system'; }
  } catch (e) { /* ignore */ }
  let tz = stored(TZ_KEY, '') || (Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC');

  function t(key) { return (I18N[lang] && I18N[lang][key]) || I18N.en[key]; }

  /* ---------- theme ---------- */
  function resolveDark() {
    if (themePref === 'light') return false;
    if (themePref === 'dark') return true;
    if (themePref === 'scheduled') {
      try {
        const fmt = new Intl.DateTimeFormat('en-GB', { timeZone: tz, hour: '2-digit', hour12: false });
        const hour = parseInt(fmt.format(new Date()), 10);
        return !(hour >= 7 && hour < 19);
      } catch (e) { return false; }
    }
    return window.matchMedia('(prefers-color-scheme: dark)').matches;
  }

  function applyTheme() {
    const dark = resolveDark();
    document.documentElement.dataset.theme = dark ? 'dark' : 'light';
    document.documentElement.dataset.themePref = themePref;
    document.querySelectorAll('.theme-opts button').forEach(function (b) {
      b.classList.toggle('on', b.dataset.themePref === themePref);
    });
    const tb = document.getElementById('theme-btn');
    if (tb) {
      const label = tb.querySelector('span');
      if (label) label.textContent = t('themeBtn');
      tb.setAttribute('aria-expanded', document.querySelector('.theme-panel.open') ? 'true' : 'false');
    }
    refreshLangButton();
    const panel = document.querySelector('.theme-panel');
    if (panel) {
      const h4 = panel.querySelector('h4'); if (h4) h4.textContent = t('theme');
      panel.querySelectorAll('.theme-opts button').forEach(function (b) { b.textContent = t(b.dataset.themePref); });
      const lab = panel.querySelector('label[for="tz-select"]'); if (lab) lab.textContent = t('timezone');
      const hint = panel.querySelector('.hint'); if (hint) hint.textContent = t('themeHint');
    }
  }

  function buildThemePanel() {
    if (document.querySelector('.theme-panel')) return;
    const panel = document.createElement('div');
    panel.className = 'theme-panel';
    panel.setAttribute('role', 'dialog');
    panel.setAttribute('aria-label', 'Theme');
    panel.innerHTML =
      '<h4>' + t('theme') + '</h4>' +
      '<div class="theme-opts">' +
      ['system', 'light', 'dark', 'scheduled'].map(function (k) {
        return '<button type="button" data-theme-pref="' + k + '">' + t(k) + '</button>';
      }).join('') +
      '</div>' +
      '<label for="tz-select">' + t('timezone') + '</label>' +
      '<select id="tz-select"></select>' +
      '<p class="hint">' + t('themeHint') + '</p>';
    document.body.appendChild(panel);
    const sel = panel.querySelector('#tz-select');
    let zones = [];
    try { zones = Intl.supportedValuesOf('timeZone'); } catch (e) { zones = []; }
    if (zones.indexOf(tz) < 0) zones = [tz].concat(zones);
    const frag = document.createDocumentFragment();
    zones.forEach(function (z) {
      const o = document.createElement('option'); o.value = z; o.textContent = z.replace(/_/g, ' '); frag.appendChild(o);
    });
    sel.appendChild(frag);
    sel.value = tz;
    sel.addEventListener('change', function () {
      tz = sel.value; store(TZ_KEY, tz); applyTheme();
    });
    panel.querySelectorAll('.theme-opts button').forEach(function (btn) {
      btn.addEventListener('click', function () {
        themePref = btn.dataset.themePref; store(THEME_KEY, themePref); applyTheme();
      });
    });
    const tb = document.getElementById('theme-btn');
    if (tb) tb.addEventListener('click', function (e) {
      e.stopPropagation();
      panel.classList.toggle('open');
      tb.setAttribute('aria-expanded', panel.classList.contains('open') ? 'true' : 'false');
    });
    document.addEventListener('click', function (e) {
      if (!panel.classList.contains('open')) return;
      if (panel.contains(e.target) || (tb && tb.contains(e.target))) return;
      panel.classList.remove('open');
      if (tb) tb.setAttribute('aria-expanded', 'false');
    });
    document.addEventListener('keydown', function (e) {
      if (e.key === 'Escape') {
        panel.classList.remove('open');
        if (tb) tb.setAttribute('aria-expanded', 'false');
      }
    });
  }

  /* ---------- language ---------- */
  function refreshLangButton() {
    const lb = document.getElementById('lang-btn');
    if (!lb) return;
    const b = lb.querySelector('b');
    if (b) b.textContent = t('langBtn');
    lb.setAttribute('aria-label', lang === 'zh' ? 'Switch to English' : '切换到中文');
  }

  const enAttrs = new WeakMap();

  function applyLang(next) {
    lang = next;
    store(LANG_KEY, lang);
    document.documentElement.lang = lang === 'zh' ? 'zh-CN' : 'en';
    document.querySelectorAll('[data-zh]').forEach(function (el) {
      if (!el.dataset.enHtml) el.dataset.enHtml = el.innerHTML;
      el.innerHTML = lang === 'zh' ? el.dataset.zh : el.dataset.enHtml;
    });
    document.querySelectorAll('[data-zh-attr]').forEach(function (el) {
      const parts = el.dataset.zhAttr.split('|');
      if (parts.length < 3) return;
      const attr = parts[0], en = parts[1], zh = parts[2];
      let cache = enAttrs.get(el);
      if (!cache) { cache = {}; enAttrs.set(el, cache); }
      if (!(attr in cache)) cache[attr] = en;
      el.setAttribute(attr, lang === 'zh' ? zh : cache[attr]);
    });
    if (document.body && document.body.dataset.zhTitle) {
      if (!document.body.dataset.enTitle) document.body.dataset.enTitle = document.title;
      document.title = lang === 'zh' ? document.body.dataset.zhTitle : document.body.dataset.enTitle;
    }
    refreshLangButton();
    const panel = document.querySelector('.theme-panel');
    if (panel) {
      const h4 = panel.querySelector('h4'); if (h4) h4.textContent = t('theme');
      panel.querySelectorAll('.theme-opts button').forEach(function (b) { b.textContent = t(b.dataset.themePref); });
      const lab = panel.querySelector('label[for="tz-select"]'); if (lab) lab.textContent = t('timezone');
      const hint = panel.querySelector('.hint'); if (hint) hint.textContent = t('themeHint');
    }
    document.dispatchEvent(new CustomEvent('mecs:lang', { detail: { lang: lang } }));
  }

  /* ---------- input rules + overlay scrollbar ---------- */
  function installInputRules() {
    document.addEventListener('dragstart', function (e) { e.preventDefault(); });
    document.addEventListener('keydown', function (e) {
      if (!(e.ctrlKey || e.metaKey) || e.key.toLowerCase() !== 'a') return;
      const el = e.target;
      const tag = el && el.tagName ? el.tagName : '';
      if (tag === 'INPUT' || tag === 'TEXTAREA' || (el && el.isContentEditable)) return;
      e.preventDefault();
      const sel = window.getSelection();
      if (!sel) return;
      let node = sel.anchorNode, pre = null;
      while (node && node !== document.body) {
        if (node.nodeType === 1 && (node.tagName === 'PRE' || node.tagName === 'CODE')) {
          pre = node.tagName === 'PRE' ? node : node.closest('pre');
          break;
        }
        node = node.parentNode;
      }
      if (pre) {
        const range = document.createRange();
        range.selectNodeContents(pre);
        sel.removeAllRanges();
        sel.addRange(range);
      } else {
        sel.removeAllRanges();
      }
    });
  }

  function installOverlayScrollbar() {
    const bar = document.createElement('div');
    bar.className = 'pscroll';
    bar.setAttribute('aria-hidden', 'true');
    const thumb = document.createElement('i');
    bar.appendChild(thumb);
    document.body.appendChild(bar);
    let hideTimer = 0, dragging = false, startY = 0, startScroll = 0;

    function metrics() {
      const doc = document.documentElement;
      const view = window.innerHeight || doc.clientHeight;
      const full = Math.max(doc.scrollHeight, document.body.scrollHeight, view);
      const maxScroll = Math.max(1, full - view);
      const track = Math.max(120, view - 8);
      const h = Math.max(34, Math.round(track * (view / full)));
      const range = Math.max(1, track - h);
      return { track: track, height: h, range: range, maxScroll: maxScroll };
    }
    function paint() {
      const m = metrics();
      const y = Math.min(1, Math.max(0, (window.scrollY || 0) / m.maxScroll));
      thumb.style.height = m.height + 'px';
      thumb.style.transform = 'translateY(' + Math.round(4 + y * m.range) + 'px)';
      document.documentElement.classList.toggle('at-top', (window.scrollY || 0) <= 0);
    }
    function flash() {
      bar.classList.add('show');
      clearTimeout(hideTimer);
      hideTimer = setTimeout(function () { if (!dragging) bar.classList.remove('show'); }, 900);
    }
    thumb.addEventListener('pointerdown', function (e) {
      e.preventDefault();
      dragging = true;
      startY = e.clientY;
      startScroll = window.scrollY || 0;
      bar.classList.add('drag');
      try { thumb.setPointerCapture(e.pointerId); } catch (err) { /* ignore */ }
    });
    thumb.addEventListener('pointermove', function (e) {
      if (!dragging) return;
      const m = metrics();
      const dy = e.clientY - startY;
      const scroll = startScroll + (dy / m.range) * m.maxScroll;
      window.scrollTo({ top: Math.max(0, scroll), behavior: 'auto' });
    });
    function endDrag(e) {
      if (!dragging) return;
      dragging = false;
      bar.classList.remove('drag');
      try { thumb.releasePointerCapture(e.pointerId); } catch (err) { /* ignore */ }
      flash();
    }
    thumb.addEventListener('pointerup', endDrag);
    thumb.addEventListener('pointercancel', endDrag);
    window.addEventListener('scroll', function () { paint(); flash(); }, { passive: true });
    window.addEventListener('resize', paint);
    paint();
  }

  function installCopyButtons() {
    document.querySelectorAll('.copy').forEach(function (btn) {
      btn.addEventListener('click', function () {
        const box = btn.closest('.code') || btn.closest('.listing');
        const pre = box ? box.querySelector('pre') : null;
        if (!pre) return;
        const text = pre.textContent;
        function done() {
          const prev = btn.textContent;
          btn.textContent = t('copied');
          setTimeout(function () { btn.textContent = prev === t('copied') ? t('copy') : prev; }, 1300);
        }
        if (navigator.clipboard && navigator.clipboard.writeText) {
          navigator.clipboard.writeText(text).then(done, function () { fallback(text); done(); });
        } else { fallback(text); done(); }
      });
    });
    function fallback(text) {
      const ta = document.createElement('textarea');
      ta.value = text; ta.style.position = 'fixed'; ta.style.opacity = '0';
      document.body.appendChild(ta); ta.select();
      try { document.execCommand('copy'); } catch (e) { /* ignore */ }
      ta.remove();
    }
  }

  /* ---------- workbench: class diagram, layers, schedule, inspector ---------- */
  const SPECS = {
    world: {
      en: { name: 'World', kind: 'class · world', resp: 'Owns slot arrays, component metadata, masks, columnar data, relations, hook and observer registries, and the deferred command queue.', members: 'spawn · register_component · insert · remove · has · get · query1 · queue · flush · set_parent · children_of · advance_tick', collab: 'Entity, ComponentMeta, AccessSet, Schedule' },
      zh: { name: 'World', kind: '类 · world', resp: '拥有槽位数组、组件元数据、位掩码、列式数据、关系映射、钩子与观察者注册表，以及延迟命令队列。', members: 'spawn · register_component · insert · remove · has · get · query1 · queue · flush · set_parent · children_of · advance_tick', collab: 'Entity、ComponentMeta、AccessSet、Schedule' },
    },
    entity: {
      en: { name: 'Entity', kind: 'struct · spec', resp: 'Generational handle: slot index plus the generation current when the handle was issued.', members: '+ index : Int32\n+ generation : Int32', collab: 'World, Trigger, relation maps' },
      zh: { name: 'Entity', kind: '结构体 · spec', resp: '世代句柄：槽位下标加上签发时的世代号。', members: '+ index : Int32\n+ generation : Int32', collab: 'World、Trigger、关系映射' },
    },
    compid: {
      en: { name: 'ComponentId', kind: 'struct · spec', resp: 'Opaque dense registration index; bit position in masks and key of the data columns.', members: '+ id : Int32', collab: 'ComponentMeta, AccessSet, Trigger' },
      zh: { name: 'ComponentId', kind: '结构体 · spec', resp: '不透明的稠密注册编号；既是用位掩码中的位位置，也是列数据的键。', members: '+ id : Int32', collab: 'ComponentMeta、AccessSet、Trigger' },
    },
    meta: {
      en: { name: 'ComponentMeta', kind: 'struct · spec', resp: 'Registration descriptor: identity, storage kind, required dependencies and default value.', members: 'id · name · storage · required · default_val', collab: 'World::register_component, insert' },
      zh: { name: 'ComponentMeta', kind: '结构体 · spec', resp: '注册描述符：身份、存储类型、必需依赖与默认值。', members: 'id · name · storage · required · default_val', collab: 'World::register_component、insert' },
    },
    hook: {
      en: { name: 'HookEvent', kind: 'enumeration · spec', resp: 'Lifecycle event kinds delivered to hooks and observers.', members: 'OnAdd · OnInsert · OnReplace · OnRemove', collab: 'Trigger, World' },
      zh: { name: 'HookEvent', kind: '枚举 · spec', resp: '投递给钩子与观察者的生命周期事件种类。', members: 'OnAdd · OnInsert · OnReplace · OnRemove', collab: 'Trigger、World' },
    },
    trigger: {
      en: { name: 'Trigger', kind: 'struct · spec', resp: 'Observer payload identifying the entity, component and event.', members: 'entity : Entity\nevent : HookEvent\ncomponent : ComponentId', collab: 'World observers' },
      zh: { name: 'Trigger', kind: '结构体 · spec', resp: '观察者载荷，标明实体、组件与事件。', members: 'entity : Entity\nevent : HookEvent\ncomponent : ComponentId', collab: 'World 观察者' },
    },
    access: {
      en: { name: 'AccessSet', kind: 'struct · spec', resp: 'Declares the components a system reads and writes; the only predicate the scheduler needs.', members: 'reads : Array[ComponentId]\nwrites : Array[ComponentId]\nconflicts_with(other) → Bool', collab: 'Schedule, SystemEntry' },
      zh: { name: 'AccessSet', kind: '结构体 · spec', resp: '声明系统读取与写入的组件；是调度器唯一需要的判据。', members: 'reads : Array[ComponentId]\nwrites : Array[ComponentId]\nconflicts_with(other) → Bool', collab: 'Schedule、SystemEntry' },
    },
    plugin: {
      en: { name: 'Plugin', kind: 'open trait · spec', resp: 'Extension point for subsystems outside the core. Implement it for your own type without modifying moonecs.', members: 'name(Self) → String\nbuild(Self, Array[String]) → Unit', collab: 'External subsystems' },
      zh: { name: 'Plugin', kind: '开放 trait · spec', resp: '核心之外子系统的扩展点；为自己的类型实现即可，无需修改 moonecs。', members: 'name(Self) → String\nbuild(Self, Array[String]) → Unit', collab: '外部子系统' },
    },
    sched: {
      en: { name: 'Schedule', kind: 'class · sched', resp: 'Stores systems, derives conflict-free waves through moongraph, and dispatches them sequentially or through moonsync.', members: 'add_system(...)\nbuild_waves()\nrun(world)\nrun_parallel(world, schedule~, grain~)', collab: 'SystemEntry, AccessSet, World, Graph' },
      zh: { name: 'Schedule', kind: '类 · sched', resp: '保存系统，经 moongraph 推导无冲突波次，再顺序或经 moonsync 并行派发。', members: 'add_system(...)\nbuild_waves()\nrun(world)\nrun_parallel(world, schedule~, grain~)', collab: 'SystemEntry、AccessSet、World、Graph' },
    },
    system: {
      en: { name: 'SystemEntry', kind: 'struct · sched', resp: 'One registered system: name, declared access set, explicit after constraints and the run function.', members: 'name : String\naccess : AccessSet\nafter : Array[String]\nrun_fn : (World) -> Unit', collab: 'Schedule, AccessSet, World' },
      zh: { name: 'SystemEntry', kind: '结构体 · sched', resp: '一条已注册系统：名称、声明的访问集、显式 after 约束与执行函数。', members: 'name : String\naccess : AccessSet\nafter : Array[String]\nrun_fn : (World) -> Unit', collab: 'Schedule、AccessSet、World' },
    },
    'sys-move': {
      en: { name: 'move', kind: 'system · wave I', resp: 'Reads Vel, writes Pos. Disjoint from animate, so both share wave I.', members: 'reads: Vel\nwrites: Pos\nafter: —', collab: 'animate (same wave)' },
      zh: { name: 'move', kind: '系统 · 第 I 波', resp: '读取 Vel，写入 Pos；与 animate 无交集，因此同处第 I 波。', members: 'reads: Vel\nwrites: Pos\nafter: —', collab: 'animate（同波）' },
    },
    'sys-animate': {
      en: { name: 'animate', kind: 'system · wave I', resp: 'Reads and writes Sprite. Runs beside move in wave I.', members: 'reads: Sprite\nwrites: Sprite\nafter: —', collab: 'move (same wave)' },
      zh: { name: 'animate', kind: '系统 · 第 I 波', resp: '读写 Sprite；在第 I 波与 move 并行。', members: 'reads: Sprite\nwrites: Sprite\nafter: —', collab: 'move（同波）' },
    },
    'sys-render': {
      en: { name: 'render', kind: 'system · wave II', resp: 'Reads Pos and Sprite. Conflicts with both writers in wave I, so it waits for wave II.', members: 'reads: Pos, Sprite\nwrites: —\nafter: —', collab: 'move, animate → render' },
      zh: { name: 'render', kind: '系统 · 第 II 波', resp: '读取 Pos 与 Sprite；与第 I 波两个写者冲突，因此排到第 II 波。', members: 'reads: Pos, Sprite\nwrites: —\nafter: —', collab: 'move、animate → render' },
    },
    'sys-cleanup': {
      en: { name: 'cleanup', kind: 'system · wave III', resp: 'Writes Pos and is explicitly ordered after render; it also conflicts with move.', members: 'reads: —\nwrites: Pos\nafter: render', collab: 'render → cleanup' },
      zh: { name: 'cleanup', kind: '系统 · 第 III 波', resp: '写入 Pos，并显式排在 render 之后；与 move 也存在写写冲突。', members: 'reads: —\nwrites: Pos\nafter: render', collab: 'render → cleanup' },
    },
    'layer-l0': {
      en: { name: 'L0 · Facade', kind: 'layer · moonecs', resp: 'Thin entry surface re-exporting constructors and the access-set helper.', members: 'world() → World\nschedule() → Schedule\naccess(reads~, writes~) → AccessSet', collab: 'spec, world, sched' },
      zh: { name: 'L0 · 门面', kind: '层 · moonecs', resp: '薄入口层，重导出构造器与访问集助手。', members: 'world() → World\nschedule() → Schedule\naccess(reads~, writes~) → AccessSet', collab: 'spec、world、sched' },
    },
    'layer-l1': {
      en: { name: 'L1 · Contracts', kind: 'layer · spec', resp: 'Pure data and traits shared by all runtime packages. No storage code and no I/O.', members: 'Entity · ComponentId · ComponentMeta\nHookEvent · Trigger · AccessSet · Plugin', collab: 'imported by world, sched, root' },
      zh: { name: 'L1 · 契约', kind: '层 · spec', resp: '所有运行时包共享的纯数据与 trait；不含存储代码与 I/O。', members: 'Entity · ComponentId · ComponentMeta\nHookEvent · Trigger · AccessSet · Plugin', collab: '被 world、sched、root 导入' },
    },
    'layer-l2': {
      en: { name: 'L2 · Runtime', kind: 'layer · world + sched', resp: 'Two independent runtimes: World owns entity storage; Schedule derives waves and dispatches them. They meet only through spec types.', members: 'World\nSchedule · SystemEntry', collab: 'spec, moongraph, moonsync' },
      zh: { name: 'L2 · 运行时', kind: '层 · world + sched', resp: '两个独立运行时：World 负责实体存储，Schedule 推导并派发波次；二者只通过 spec 类型相遇。', members: 'World\nSchedule · SystemEntry', collab: 'spec、moongraph、moonsync' },
    },
    'layer-l3': {
      en: { name: 'L3 · Proof & external', kind: 'layer · laws + moonbitstack/*', resp: 'Leaf packages: formal propositions and utility libraries. Nothing here imports upward.', members: 'laws · moonstl · moongraph · moonast · moonsync', collab: 'none upward' },
      zh: { name: 'L3 · 证明与外部', kind: '层 · laws + moonbitstack/*', resp: '叶子包：形式命题与工具库；这里没有任何向上的导入。', members: 'laws · moonstl · moongraph · moonast · moonsync', collab: '无向上依赖' },
    },
    ext: {
      en: { name: 'External utilities', kind: 'package group', resp: 'moonstl supplies BitSet and sequence primitives, moongraph the DAG and topological generations, moonsync parallel dispatch, moonast the component annotation.', members: 'moonstl · moongraph · moonsync · moonast', collab: 'world, sched, spec' },
      zh: { name: '外部工具库', kind: '包组', resp: 'moonstl 提供 BitSet 与序列原语，moongraph 提供 DAG 与拓扑分层，moonsync 负责并行派发，moonast 负责组件注解。', members: 'moonstl · moongraph · moonsync · moonast', collab: 'world、sched、spec' },
    },
  };

  const SYSTEM_ACCESS = {
    move: { r: 'Vel', w: 'Pos' },
    animate: { r: 'Sprite', w: 'Sprite' },
    render: { r: 'Pos, Sprite', w: '' },
    cleanup: { r: '', w: 'Pos', after: 'render' },
  };

  let currentSpec = 'world';

  function initWorkbench() {
    const root = document.querySelector('.workbench');
    if (!root) return;
    const uml = root.querySelector('.uml');
    const groups = uml ? Array.prototype.slice.call(uml.querySelectorAll('.umlclass')) : [];
    const edges = uml ? Array.prototype.slice.call(uml.querySelectorAll('.edge')) : [];
    const handles = uml ? uml.querySelector('#uml-handles') : null;
    const snodes = Array.prototype.slice.call(root.querySelectorAll('.snode'));
    const treeItems = Array.prototype.slice.call(root.querySelectorAll('.wb-tree button.item'));
    const lrows = Array.prototype.slice.call(root.querySelectorAll('.lrow'));
    const insp = root.querySelector('.insp');
    const inspKind = root.querySelector('.insp-kind');
    const tabs = Array.prototype.slice.call(root.querySelectorAll('.wb-tab'));
    const panes = Array.prototype.slice.call(root.querySelectorAll('.wb-pane'));

    function ensureTabVisible(tb) {
      const strip = tb.parentElement;
      if (!strip) return;
      const r = tb.getBoundingClientRect(), cr = strip.getBoundingClientRect();
      if (r.left < cr.left) strip.scrollLeft -= (cr.left - r.left + 8);
      else if (r.right > cr.right) strip.scrollLeft += (r.right - cr.right + 8);
    }

    function activate(name) {
      tabs.forEach(function (tb) {
        const on = tb.dataset.pane === name;
        tb.setAttribute('aria-selected', on ? 'true' : 'false');
        if (on) ensureTabVisible(tb);
      });
      panes.forEach(function (p) { p.classList.toggle('active', p.id === 'wb-pane-' + name); });
      root.classList.toggle('live-mode', name === 'live');
      if (name === 'live') bootEngine();
    }

    function renderInspector() {
      if (!insp) return;
      const s = SPECS[currentSpec];
      if (!s) return;
      const loc = s[lang] || s.en;
      if (inspKind) inspKind.textContent = loc.kind.split(' · ')[0];
      const lines = loc.members.split('\n').map(function (l) {
        return '<div>' + l.replace(/&/g, '&amp;').replace(/</g, '&lt;') + '</div>';
      }).join('');
      insp.innerHTML =
        '<div class="who"><span class="glyph-sm"></span><b>' + loc.name + '</b></div>' +
        '<span class="kind">' + loc.kind + '</span>' +
        '<div class="field"><span class="fk">' + (lang === 'zh' ? '职责' : 'Responsibility') + '</span><div class="fv">' + loc.resp + '</div></div>' +
        '<div class="field"><span class="fk">' + (lang === 'zh' ? '成员' : 'Members') + '</span><div class="fv mono">' + lines + '</div></div>' +
        '<div class="field"><span class="fk">' + (lang === 'zh' ? '协作者' : 'Collaborators') + '</span><div class="fv">' + loc.collab + '</div></div>';
    }

    function drawHandles(g) {
      if (!handles) return;
      while (handles.firstChild) handles.removeChild(handles.firstChild);
      if (!g || typeof g.getBBox !== 'function') return;
      const b = g.getBBox();
      const pad = 4, sz = 6;
      const pts = [
        [b.x - pad, b.y - pad],
        [b.x + b.width + pad - sz, b.y - pad],
        [b.x - pad, b.y + b.height + pad - sz],
        [b.x + b.width + pad - sz, b.y + b.height + pad - sz],
      ];
      pts.forEach(function (p) {
        const r = document.createElementNS('http://www.w3.org/2000/svg', 'rect');
        r.setAttribute('x', String(p[0])); r.setAttribute('y', String(p[1]));
        r.setAttribute('width', String(sz)); r.setAttribute('height', String(sz));
        r.setAttribute('fill', 'var(--canvas)');
        r.setAttribute('stroke', 'var(--sel)');
        r.setAttribute('stroke-width', '1.4');
        handles.appendChild(r);
      });
    }

    function select(key, opts) {
      opts = opts || {};
      const spec = SPECS[key];
      if (!spec) return;
      currentSpec = key;
      const isClass = groups.some(function (g) { return g.dataset.k === key; });
      groups.forEach(function (g) { g.classList.toggle('sel', g.dataset.k === key); });
      edges.forEach(function (e) {
        const on = e.dataset.from === key || e.dataset.to === key;
        e.classList.toggle('on', on);
        const m = e.dataset.marker;
        if (m) e.setAttribute('marker-end', on ? 'url(#' + m + '-sel)' : 'url(#' + m + ')');
      });
      const g = groups.filter(function (x) { return x.dataset.k === key; })[0];
      drawHandles(g || null);
      snodes.forEach(function (n) { n.classList.toggle('sel', n.dataset.k === key); });
      lrows.forEach(function (r) { r.classList.toggle('sel', r.dataset.k === key); });
      treeItems.forEach(function (b) { b.classList.toggle('sel', b.dataset.k === key); });
      renderInspector();
      if (!opts.keepTab) {
        if (isClass) activate('class');
        else if (key.indexOf('sys-') === 0) activate('schedule');
        else if (key.indexOf('layer-') === 0) activate('layers');
      }
    }

    function openPane(name) {
      activate(name);
      if (name === 'schedule' && !root.querySelector('.snode.sel')) select('sys-move', { keepTab: true });
      else if (name === 'layers' && !root.querySelector('.lrow.sel')) select('layer-l1', { keepTab: true });
      else if (name === 'class' && !groups.some(function (g) { return g.classList.contains('sel'); })) select('world', { keepTab: true });
    }

    tabs.forEach(function (tb) {
      tb.addEventListener('click', function () {
        if (tb.dataset.pane === 'start') {
          tabs.forEach(function (x) { x.setAttribute('aria-selected', x === tb ? 'true' : 'false'); });
          panes.forEach(function (p) { p.classList.toggle('active', p.id === 'wb-pane-start'); });
          root.classList.remove('live-mode');
          ensureTabVisible(tb);
          return;
        }
        openPane(tb.dataset.pane);
      });
    });

    groups.forEach(function (g) {
      g.addEventListener('click', function () { select(g.dataset.k); });
      g.addEventListener('keydown', function (ev) {
        if (ev.key === 'Enter' || ev.key === ' ') { ev.preventDefault(); select(g.dataset.k); }
      });
    });
    snodes.forEach(function (n) {
      n.addEventListener('click', function () { select(n.dataset.k); });
      n.addEventListener('keydown', function (ev) {
        if (ev.key === 'Enter' || ev.key === ' ') { ev.preventDefault(); select(n.dataset.k); }
      });
    });
    lrows.forEach(function (r) { r.addEventListener('click', function () { select(r.dataset.k); }); });
    treeItems.forEach(function (b) { b.addEventListener('click', function () { select(b.dataset.k); }); });

    select('world', { keepTab: true });
    const hash = (location.hash || '').replace('#', '');
    const initial = root.dataset.initial || '';
    if (hash && (hash === 'live' || hash === 'schedule' || hash === 'layers' || hash === 'start') && !root.dataset.lockedTab) openPane(hash);
    else if (initial) openPane(initial);
    document.addEventListener('mecs:lang', renderInspector);
    root._mecsOpenPane = openPane;
  }

  /* ---------- live world panel (compiled MoonBit engine) ---------- */
  let engine = null;
  let engineTried = false;
  let lastState = null;

  function liveRoot() { return document.querySelector('.workbench .live'); }

  function renderLive(st) {
    if (!st || !st.handles) return;
    lastState = st;
    const root = liveRoot();
    if (!root) return;
    const last = root.querySelector('.live-last');
    if (last) last.innerHTML = '<b>' + (lang === 'zh' ? '最近操作' : 'LAST') + '</b>' + escapeHtml(st.last || '');
    const body = root.querySelector('.live-table-body');
    if (body) {
      body.innerHTML = st.handles.map(function (h) {
        const stale = !h.alive;
        const cells = [
          ['0', h.pos], ['1', h.vel], ['2', h.sprite], ['3', h.shield],
        ].map(function (pair) {
          const on = pair[1] !== null && pair[1] !== undefined;
          return '<td><button type="button" class="cellbtn' + (on ? ' on' : '') + '" data-hid="' + h.id + '" data-comp="' + pair[0] + '"' +
            (stale ? ' disabled' : '') + '>' + (on ? escapeHtml(pair[1]) : '—') + '</button></td>';
        }).join('');
        const aliveOptions = st.handles.filter(function (o) { return o.alive && o.id !== h.id; });
        const opts = ['<option value="-1">—</option>'].concat(aliveOptions.map(function (o) {
          return '<option value="' + o.id + '"' + (h.parent === o.id ? ' selected' : '') + '>e' + o.slot + '.g' + o.gen + '</option>';
        })).join('');
        return '<tr' + (stale ? ' class="stale"' : '') + '>' +
          '<td class="ent">e' + h.slot + '<small>gen ' + h.gen + ' · ' + h.mask + (stale ? ' · stale' : '') + '</small></td>' +
          cells +
          '<td><select class="parentsel" data-hid="' + h.id + '"' + (stale ? ' disabled' : '') + '>' + opts + '</select></td>' +
          '<td><button type="button" class="rowbtn" data-despawn="' + h.id + '"' + (stale ? ' disabled' : '') + '>' + (lang === 'zh' ? '移除' : 'kill') + '</button></td>' +
          '</tr>';
      }).join('');
    }
    const arch = root.querySelector('.live-arch');
    if (arch) {
      if (!st.archetypes.length) arch.innerHTML = '<div class="arch-row">' + (lang === 'zh' ? '世界中暂无存活实体' : 'no live entities') + '</div>';
      else {
        arch.innerHTML = st.archetypes.map(function (a) {
          const bits = a.mask.replace('0b', '').split('');
          const names = ['Pos', 'Vel', 'Sprite', 'Shield'].filter(function (_, i) { return bits[i] === '1'; });
          const ids = a.handles.map(function (hid) {
            const h = st.handles[hid]; return 'e' + h.slot;
          }).join(' ');
          return '<div class="arch-row"><b>' + a.mask + '</b><span class="comps">' + (names.join(' · ') || '—') + '</span><span class="ids">' + ids + '</span></div>';
        }).join('');
      }
    }
    const gens = root.querySelector('.live-gens');
    if (gens) {
      gens.innerHTML = st.handles.map(function (h) {
        return '<span class="slot-chip ' + (h.alive ? 'alive' : 'stale') + '">e' + h.slot + '.g' + h.gen + '</span>';
      }).join('');
    }
    const rel = root.querySelector('.live-rel');
    if (rel) {
      const rows = st.handles.filter(function (h) { return h.alive && h.parent >= 0; }).map(function (h) {
        const p = st.handles[h.parent];
        return '<div class="arch-row"><b>e' + h.slot + '</b><span class="comps">ChildOf</span><span class="ids">e' + p.slot + '</span></div>';
      });
      rel.innerHTML = rows.length ? rows.join('') : '<div class="arch-row">' + (lang === 'zh' ? '暂无父子关系' : 'no relations yet') + '</div>';
    }
    const waves = root.querySelector('.live-waves');
    if (waves) {
      waves.innerHTML = st.waves.map(function (wave, i) {
        const nodes = wave.map(function (name) {
          const a = SYSTEM_ACCESS[name] || { r: '', w: '' };
          const parts = [];
          if (a.r) parts.push('r:' + a.r);
          if (a.w) parts.push('w:' + a.w);
          return '<span class="node' + (a.w ? ' w' : '') + '">' + name + '<em>' + parts.join(' ') + '</em></span>';
        }).join('');
        return '<div class="wrow"><div class="wl">W' + (i + 1) + '</div><div class="wr">' + nodes + '</div></div>';
      }).join('');
    }
    const trace = root.querySelector('.live-trace');
    if (trace) {
      trace.innerHTML = st.trace.length ? st.trace.map(function (x) {
        const cls = x.indexOf('observer') === 0 ? 'obs' : 'hk';
        return '<span class="' + cls + '">' + escapeHtml(x) + '</span>';
      }).join('') : '<span>' + (lang === 'zh' ? '尚无事件' : 'no events yet') + '</span>';
    }
  }

  function escapeHtml(s) {
    return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
  }

  function callEngine(fn) {
    if (!engine) return;
    try {
      const raw = fn(engine);
      if (typeof raw === 'string') renderLive(JSON.parse(raw));
    } catch (e) {
      const last = liveRoot() ? liveRoot().querySelector('.live-last') : null;
      if (last) last.textContent = 'engine error: ' + (e && e.message ? e.message : String(e));
    }
  }

  let liveWired = false;
  function wireLive() {
    if (liveWired) return;
    const root = liveRoot();
    if (!root) return;
    liveWired = true;
    root.addEventListener('click', function (e) {
      const cell = e.target.closest('.cellbtn');
      if (cell) { callEngine(function (M) { return M.mecs_toggle(Number(cell.dataset.hid), Number(cell.dataset.comp)); }); return; }
      const kill = e.target.closest('[data-despawn]');
      if (kill) { callEngine(function (M) { return M.mecs_despawn(Number(kill.dataset.despawn)); }); }
    });
    root.addEventListener('change', function (e) {
      const sel = e.target.closest('.parentsel');
      if (sel) { callEngine(function (M) { return M.mecs_parent(Number(sel.dataset.hid), Number(sel.value)); }); }
    });
    root.addEventListener('click', function (e) {
      const act = e.target.closest('[data-live-act]');
      if (!act) return;
      const a = act.dataset.liveAct;
      if (a === 'spawn') callEngine(function (M) { return M.mecs_spawn(); });
      else if (a === 'run') callEngine(function (M) { return M.mecs_run(); });
      else if (a === 'reset') callEngine(function (M) { return M.mecs_reset(); });
    });
    document.addEventListener('mecs:lang', function () { if (lastState) renderLive(lastState); else renderInspector(); });
  }

  function bootEngine() {
    wireLive();
    if (engine || engineTried) return;
    engineTried = true;
    import('../engine/moonecs.js').then(function (mod) {
      engine = mod;
      window.MoonECSEngine = mod;
      callEngine(function (M) { return M.mecs_state(); });
    }).catch(function () {
      const root = liveRoot();
      if (root) {
        const miss = document.createElement('div');
        miss.className = 'engine-missing';
        miss.textContent = lang === 'zh'
          ? '尚未加载编译产物 docs/engine/moonecs.js。请在工作区运行：moon build --target js --release src/examples/browser，并将产物复制到 docs/engine/moonecs.js（Docs 工作流会自动完成）。'
          : 'The compiled engine docs/engine/moonecs.js is not built yet. Run moon build --target js --release src/examples/browser and copy the output to docs/engine/moonecs.js (the Docs workflow does this automatically).';
        const wrap = root.querySelector('.live-left');
        if (wrap) wrap.appendChild(miss);
      }
    });
  }

  /* ---------- boot ---------- */
  function boot() {
    buildThemePanel();
    applyTheme();
    applyLang(lang);
    installInputRules();
    installOverlayScrollbar();
    installCopyButtons();
    initWorkbench();
    wireLive();
    if (document.querySelector('.workbench .wb-pane.active#wb-pane-live')) bootEngine();

    document.addEventListener('mecs:lang', function () {
      const lastBtn = document.querySelector('[data-live-last]');
      if (lastBtn) lastBtn.textContent = t('last');
    });

    const lb = document.getElementById('lang-btn');
    if (lb) lb.addEventListener('click', function () { applyLang(lang === 'zh' ? 'en' : 'zh'); });

    window.matchMedia('(prefers-color-scheme: dark)').addEventListener('change', function () {
      if (themePref === 'system') applyTheme();
    });
    setInterval(function () { if (themePref === 'scheduled') applyTheme(); }, 60000);
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
  else boot();
})();
