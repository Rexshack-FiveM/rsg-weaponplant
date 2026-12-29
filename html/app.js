// The page of the weapons plant (door, laptop, bench), of the sales desk and of the police armory, and the small panel for work and vans.
// It only shows what the server sends and asks for changes.
const app = document.getElementById('app')
const hud = document.getElementById('hud')
const S = { boxes: {}, labels: {}, data: null, tab: 'work', people: null, confirm: null, busy: false, fields: {}, load: {}, trace: null }
const huds = {}

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue
    if (k === 'class') el.className = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) el.append(kid)
  return el
}

const NS = 'http://www.w3.org/2000/svg'
const PATHS = { plant: 'M3 21V10l6 4v-4l6 4V4h5v17zM7 17h2M12 17h2', gun: 'M3 7h18v4h-9l-2 3H8l-1 5H4l1-8H3z', shield: 'M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z', close: 'M6 6l12 12M18 6L6 18' }
function icon(name) {
  const svg = document.createElementNS(NS, 'svg')
  svg.setAttribute('viewBox', '0 0 24 24')
  svg.setAttribute('aria-hidden', 'true')
  const path = document.createElementNS(NS, 'path')
  path.setAttribute('d', PATHS[name])
  svg.append(path)
  return svg
}

const list = (x) => (Array.isArray(x) ? x : []) // an empty Lua table can arrive as an object
const t = (key, ...args) => args.reduce((text, a) => text.replace(/%[sd]/, () => a), S.labels[key] ?? key).replaceAll('%%', '%')
const money = (n) => '$' + Number(n || 0).toLocaleString('en-US')

async function post(name, data = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(data) })
    return (await res.json()) || { ok: false, err: 'err_generic' }
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}

function toast(text, good) {
  app.querySelector('.toast')?.remove()
  const el = h('div', { class: good ? 'toast good' : 'toast', role: 'alert' }, text)
  app.append(el)
  setTimeout(() => el.remove(), 4500)
}

const named = (g) => (g.count ? `${g.label} ×${g.count}` : g.label)

// One request at a time; afterwards the page is read again. Returns the answer.
async function act(name, data) {
  if (S.busy) return
  S.busy = true
  S.confirm = null
  draw()
  const res = await post(name, data)
  if (!res.close) {
    const again = await post('page')
    if (again.ok) S.data = again
  }
  S.busy = false
  S.people = null
  if (res.ok) S.fields = {}
  if (res.ok && (name === 'storeBuy' || name === 'policeTake')) S.boxes = {}
  draw()
  if (!res.ok || res.msg) toast(t(res.ok ? res.msg : res.err || 'err_generic', ...list(res.args)), res.ok)
  return res
}

const button = (cls, text, onclick, disabled) => h('button', { class: ('btn ' + cls).trim(), onclick, disabled: disabled || S.busy }, text)
// The first press asks, the second does it.
function sure(id, cls, text, question, go, disabled) {
  if (S.confirm === id) return button('stop', question, go, disabled)
  return button(cls, text, () => { S.confirm = id; draw() }, disabled)
}
function field(id, label, wide) {
  return h('input', { class: wide ? 'field wide' : 'field', type: 'text', inputMode: wide ? 'text' : 'numeric', maxLength: wide ? 20 : 9, value: S.fields[id] ?? '', placeholder: label, 'aria-label': label, 'data-field': id,
    oninput: (e) => { S.fields[id] = e.target.value } })
}
const number = (id) => { const n = Math.floor(Number(S.fields[id])); return Number.isFinite(n) && String(S.fields[id] ?? '').trim() !== '' ? n : -1 }

function bar(label, value, max) {
  const fill = h('i')
  fill.style.width = Math.max(0, Math.min(100, value / Math.max(1, max) * 100)) + '%'
  return h('div', {}, h('div', { class: 'fact' }, h('span', {}, label), h('b', {}, `${value} / ${max}`)), h('div', { class: 'bar' }, fill))
}
const card = (...kids) => h('div', { class: 'card' }, ...kids)
const heading = (title, small, ...right) => h('div', { class: 'top' }, h('div', { class: 'name' }, title, small ? h('small', {}, small) : null), ...right)

/* the plant */
function saleCard(d) {
  return card(heading(t('plant_name'), t('ui_sale_help'), h('div', { class: 'price' }, money(d.sale.price))),
    h('ol', { class: 'steps' }, ['ui_step1', 'ui_step2', 'ui_step3', 'ui_step4'].map((k) => h('li', {}, t(k)))),
    h('div', { class: 'acts' }, sure('buy', 'go', t('ui_buy'), t('ui_buy_sure', money(d.sale.price)), () => act('buy', { price: d.sale.price }), d.sale.blocked)),
    d.sale.blocked ? h('small', {}, t('err_job')) : null)
}

const needs = (g) => ['barrel', 'frame', 'mech', 'metal', 'powder'].filter((k) => g.needs[k]).map((k) => `${t('part_' + k)} ${g.needs[k]}`).join(', ')
const has = (g, d) => Object.entries(g.needs).every(([k, n]) => (d.parts[k] ?? d[k] ?? 0) >= n)

function store(d) {
  return card(h('div', { class: 'bars flat' },
    bar(t('part_metal'), d.metal, d.room.metal), bar(t('part_powder'), d.powder, d.room.powder),
    ...['barrel', 'frame', 'mech'].map((p) => bar(t('part_' + p), d.parts[p], d.room.parts)), bar(t('ui_stock'), d.stock, d.room.stock)))
}

function tabWork(d) {
  const wait = d.run?.wait || {}
  const stock = list(d.goods).filter((g) => g.stock > 0)
  return [store(d),
    d.run?.kind ? card(heading(t('ui_van_out'), d.run.label, button('', t('ui_cancel'), () => act('runCancel')))) : null,
    h('h2', {}, t('ui_materials')),
    card(heading(t('ui_order'), d.coming ? t('ui_coming', d.coming) : d.order ? t('ui_order_help', d.order.metal, d.order.powder, d.order.minutes) : t('ui_full'),
      d.order ? sure('order', 'go', money(d.order.price), t('ui_buy_sure', money(d.order.price)), () => act('order', { price: d.order.price })) : null)),
    card(heading(t('ui_fetch'), wait.fetch ? t('ui_wait', wait.fetch) : t('ui_fetch_help', d.fetch.metal, d.fetch.powder), button('', t('ui_go'), () => act('fetch'), Boolean(wait.fetch) || Boolean(d.run?.kind)))),
    card(heading(t('ui_scrap'), t('ui_scrap_help', d.scrap.each, d.scrap.have), button('', t('ui_melt'), () => act('scrap'), d.scrap.have < d.scrap.each))),
    h('h2', {}, t('ui_stock')),
    stock.length ? card(stock.map((g) => h('div', { class: 'row' }, h('div', { class: 'name' }, named(g)), h('b', {}, String(g.stock))))) : h('p', { class: 'help' }, t('ui_stock_empty'))]
}

function tabSend(d) {
  const wait = d.run?.wait?.load
  const busy = Boolean(d.run?.kind)
  const note = busy ? t('ui_van_out') + ': ' + d.run.label : wait ? t('ui_wait', wait) : t('ui_send_help', d.loadMax)
  return [h('p', { class: 'help' }, note), list(d.depots).map((depot) => {
    const rows = list(depot.rows)
    const load = S.load[depot.name] || (S.load[depot.name] = {})
    for (const r of rows) load[r.item] = Math.min(load[r.item] || 0, r.have, r.wanted)
    const sum = rows.reduce((n, r) => n + load[r.item], 0)
    const paid = rows.reduce((n, r) => n + load[r.item] * (r.pays || 0), 0)
    const step = (r, by) => { load[r.item] += by; draw() }
    return card(heading(depot.label, t('depot_' + depot.name + '_help')),
      rows.length ? rows.map((r) => h('div', { class: 'row' },
        h('div', { class: 'name' }, named(r), h('small', {}, t('ui_have_want', r.have, r.wanted) + (r.pays ? ' · ' + money(r.pays) : ''))),
        r.have ? h('div', { class: 'step' }, h('button', { class: 'btn', disabled: S.busy || load[r.item] < 1, title: t('ui_less'), 'aria-label': t('ui_less') + ' ' + r.label, onclick: () => step(r, -1) }, '−'),
          h('b', {}, String(load[r.item])),
          h('button', { class: 'btn', disabled: S.busy || sum >= d.loadMax || load[r.item] >= Math.min(r.have, r.wanted), title: t('ui_more'), 'aria-label': t('ui_more') + ' ' + r.label, onclick: () => step(r, 1) }, '+')) : h('span', { class: 'chip' }, t('ui_make_it'))))
        : h('p', { class: 'help flat' }, t('ui_nothing_for')),
      sum ? h('div', { class: 'acts' }, button('go', t('ui_load', sum) + (paid ? ' · ' + money(paid) : ''), async () => { const res = await act('load', { dest: depot.name, goods: Object.fromEntries(Object.entries(load).filter(([, n]) => n > 0)) }); if (res?.ok) S.load = {} }, busy || Boolean(wait))) : null)
  })]
}

function recipes(d, bench) {
  return card(list(d.goods).map((g) => {
    const locked = g.level > d.level
    const full = d.stock >= d.room.stock
    const why = locked ? t('ui_need_level', g.level) : g.left < 1 ? t('err_limit') : bench && full ? t('err_stock_full') : bench && !has(g, d) ? t('err_needs') : null
    return h('div', { class: 'row' }, h('div', { class: locked ? 'name off' : 'name' }, named(g), h('small', {}, needs(g)), why ? h('small', { class: 'warn' }, why) : null),
      h('span', { class: 'chip' }, t('class_' + g.class)), h('small', {}, t('ui_left', g.left, g.limit)),
      bench ? button('go', t('ui_make'), () => post('make', { item: g.item }), Boolean(why)) : null)
  }))
}

function tabMoney(d) {
  return [card(heading(t('ui_safe'), t('ui_safe_help'), h('div', { class: 'price' }, money(d.safe))),
    d.role === 'owner' ? h('div', { class: 'acts' }, field('amount', t('ui_amount')), button('go', t('ui_withdraw'), () => act('withdraw', { amount: number('amount') })), button('', t('ui_deposit'), () => act('deposit', { amount: number('amount') }))) : null),
  h('h2', {}, t('ui_history')),
  list(d.log).length ? card(list(d.log).map((l) => h('div', { class: 'row' }, h('div', { class: 'name' }, t('log_' + l.kind) + (l.item ? ': ' + l.item : ''), h('small', {}, [l.name, new Date(l.created * 1000).toLocaleString()].filter(Boolean).join(' · '))),
    l.kind !== 'made' && l.amount ? h('b', {}, money(l.amount)) : null))) : h('p', { class: 'help' }, t('ui_no_history'))]
}

async function findPeople() {
  const res = await post('nearby')
  S.people = res.ok ? list(res.people) : []
  draw()
}
function tabManage(d) {
  const team = list(d.team)
  return [h('h2', {}, t('ui_upgrades')), list(d.upgrades).map((u) => card(heading(t('up_' + u.name) + (u.level ? ` ${u.level} / ${u.max}` : ''), t('up_' + u.name + '_help'),
    u.price ? sure('up_' + u.name, '', money(u.price), t('ui_buy_sure', money(u.price)), () => act('upgrade', { name: u.name, price: u.price })) : h('span', { class: 'chip good' }, t('ui_have'))))),
  h('h2', {}, t('ui_team', team.length, d.maxTeam)),
  card(h('small', {}, t('ui_team_help')),
    team.map((p) => h('div', { class: 'person' }, h('span', {}, p.name), sure('fire_' + p.cid, '', t('ui_fire'), t('ui_sure'), () => act('fire', { cid: p.cid })))),
    S.people ? h('div', { class: 'people' }, S.people.length ? S.people.map((p) => h('div', { class: 'person' }, h('span', {}, p.name), button('go', t('ui_hire'), () => act('hire', { target: p.id })))) : h('small', {}, t('ui_nobody')))
      : team.length < d.maxTeam ? h('div', { class: 'acts' }, button('', t('ui_find'), findPeople)) : null),
  card(heading(t('ui_wage'), t('ui_wage_help', money(d.wage), money(d.maxWage)), field('wage', t('ui_amount')), button('', t('ui_save'), () => act('wage', { amount: number('wage') })))),
  h('h2', {}, t('ui_sell')),
  card(heading(t('ui_sell'), t('ui_sell_help', d.sellBack), sure('sell', '', money(d.sell), t('ui_sell_sure'), () => act('sell', { price: d.sell }), Boolean(d.run?.kind))))]
}

/* the desks */
// How many boxes to buy: only ammunition, never more than most.
function boxes(g, most) {
  const max = g.class === 'ammo' ? Math.max(1, Math.min(g.stock, most)) : 1
  const n = S.boxes[g.item] = Math.max(1, Math.min(S.boxes[g.item] || 1, max))
  const step = (key, sign, by, off) => h('button', { class: 'btn', disabled: S.busy || off, title: t(key), 'aria-label': t(key) + ' ' + g.label, onclick: () => { S.boxes[g.item] = n + by; S.confirm = null; draw() } }, sign)
  return [n, g.class === 'ammo' ? h('div', { class: 'step' }, step('ui_less', '−', -1, n < 2), h('b', {}, String(n)), step('ui_more', '+', 1, n >= max)) : null]
}
const several = (g, n) => named(g.count ? { ...g, count: g.count * n } : g)

function storePage(d) {
  const l = d.licence
  return [card(heading(t('ui_licence'), l.blocked ? t('err_licence_blocked', l.blocked) : l.left ? t('ui_licence_days', l.left) : l.tested ? t('ui_licence_none', l.days) : t('err_test_first'),
    l.left ? h('span', { class: 'chip good' }, t('ui_valid')) : null, sure('licence', l.left ? '' : 'go', money(l.price), t('ui_buy_sure', money(l.price)), () => act('licence', { price: l.price }), Boolean(l.blocked) || !l.tested))),
  h('p', { class: 'help' }, t('ui_limits', d.left.civil, d.left.ammo, d.left.part), d.imports ? h('small', {}, t('ui_imports')) : null),
  card(list(d.goods).map((g) => {
    const left = d.left[g.class === 'ammo' || g.class === 'part' ? g.class : 'civil'], [n, picker] = boxes(g, left)
    return h('div', { class: 'row' }, h('div', { class: g.stock ? 'name' : 'name off' }, several(g, n), h('small', {}, g.stock ? t('ui_in_stock', g.stock) : t('err_stock'))), picker,
      sure('b_' + g.item, 'go', money(g.price * n), t('ui_buy_sure', money(g.price * n)), () => act('storeBuy', { item: g.item, price: g.price, count: n }), !g.stock || !l.left || left < 1))
  }))]
}

async function trace() {
  S.busy = true
  draw()
  const res = await post('trace', { serial: S.fields.serial || '' })
  S.busy = false
  S.trace = res.ok ? res.trace : null
  draw()
  if (!res.ok) toast(t(res.err || 'err_generic'))
}
function policePage(d) {
  const r = S.trace
  return [h('p', { class: 'help' }, d.owned ? t('ui_police_help', d.left.guns, d.left.boxes) : t('ui_police_unowned'), d.imports ? h('small', {}, t('ui_imports')) : null),
    card(list(d.goods).map((g) => { const [n, picker] = boxes(g, g.stock); return h('div', { class: 'row' }, h('div', { class: g.stock ? 'name' : 'name off' }, several(g, n), h('small', {}, t('ui_police_row', g.stock, g.ordered)), d.owned && !g.can ? h('small', { class: 'warn' }, t('err_level')) : null),
      d.canOrder ? button('', t('ui_order_one'), () => act('policeOrder', { item: g.item }), !g.can || d.left[g.class === 'ammo' ? 'boxes' : 'guns'] < 1) : null,
      picker, sure('t_' + g.item, 'go', t('ui_take', money(g.price * n)), t('ui_sure'), () => act('policeTake', { item: g.item, price: g.price, count: n }), !g.stock)) })),
    h('h2', {}, t('ui_trace')),
    card(h('small', {}, t('ui_trace_help')), h('div', { class: 'acts' }, field('serial', t('ui_serial'), true), button('go', t('ui_find_serial'), trace)),
      r ? h('div', { class: 'people' }, h('div', { class: 'fact' }, h('span', {}, r.serial), h('b', {}, r.label)), h('div', { class: 'fact' }, h('span', {}, t('serial_' + r.kind)), h('b', {}, r.name || '?')), h('div', { class: 'fact' }, h('span', {}, t('ui_date')), h('b', {}, r.date)),
        r.licensed ? h('div', { class: 'acts' }, sure('revoke', '', t('ui_revoke'), t('ui_sure'), async () => { S.trace = null; await act('revoke', { serial: r.serial }) })) : null) : null)]
}

const TABS = { work: tabWork, make: (d) => [h('p', { class: 'help' }, t('ui_make_help')), recipes(d, false)], send: tabSend, money: tabMoney, manage: tabManage }
const TITLES = { plant: ['plant_name', 'plant'], bench: ['target_bench', 'plant'], store: ['ui_store_title', 'gun'], police: ['ui_police_title', 'shield'] }

function body(d) {
  if (d.mode === 'store') return storePage(d)
  if (d.mode === 'police') return policePage(d)
  if (d.mode === 'bench') return [recipes(d, true)]
  if (d.sale) return saleCard(d)
  if (!d.role) return h('p', { class: 'help' }, t('ui_owned_by', d.owner))
  return (TABS[S.tab] || tabWork)(d)
}

function draw() {
  const d = S.data
  if (!d) return
  const [title, picture] = TITLES[d.mode]
  const close = t('ui_close')
  const scroll = app.querySelector('.view')?.scrollTop || 0
  const focus = document.activeElement?.dataset?.field
  const label = document.activeElement?.getAttribute?.('aria-label')
  const tabs = d.mode === 'plant' && d.role ? Object.keys(TABS).filter((k) => k !== 'manage' || d.role === 'owner') : null
  app.replaceChildren(
    h('div', { class: 'head' }, h('div', { class: 'logo' }, icon(picture)), h('h1', {}, t(title), d.mode === 'plant' && d.role ? h('small', {}, t('ui_level', d.level)) : null), h('button', { class: 'x', title: close, 'aria-label': close, onclick: () => post('close') }, icon('close'))),
    tabs ? h('div', { class: 'tabs', role: 'tablist' }, tabs.map((k) => h('button', { class: 'btn', role: 'tab', 'aria-selected': String(S.tab === k), onclick: () => { S.tab = k; S.confirm = null; draw(); app.querySelector('.view').scrollTop = 0 } }, t('tab_' + k)))) : '',
    h('div', { class: 'view' }, body(d)))
  app.querySelector('.view').scrollTop = scroll
  if (focus) app.querySelector(`[data-field="${focus}"]`)?.focus()
  else if (label) [...app.querySelectorAll('[aria-label]')].find((el) => el.getAttribute('aria-label') === label)?.focus()
}

function drawHud() {
  hud.replaceChildren(...Object.values(huds).map((d) => {
    const fill = h('i')
    if (d.seconds) fill.style.animation = `fill ${d.seconds}s linear forwards`
    return h('div', { class: 'box' }, h('b', {}, d.title), h('small', {}, d.text),
      d.seconds ? h('div', { class: 'bar' }, fill) : null)
  }))
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'close') app.hidden = true
  if (data.action === 'open') {
    Object.assign(S, { labels: data.labels, data: data.data, tab: 'work', people: null, confirm: null, busy: false, fields: {}, load: {}, boxes: {}, trace: null })
    app.hidden = false
    draw()
    app.querySelector('.view').scrollTop = 0
  }
  if (data.action === 'hud') {
    if (data.data) huds[data.id] = data.data
    else delete huds[data.id]
    drawHud()
  }
})
window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !app.hidden) post('close') })
