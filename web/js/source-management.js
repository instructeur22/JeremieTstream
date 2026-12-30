'use strict';

// Curated manga/novel catalog plus the active endpoint for each framework.
let srcCatalog = null, srcActive = {};
const SRC_PAGE = 12;
let srcShown = SRC_PAGE;
async function loadSources(){
  try {
    const [catalog, state] = await Promise.all([api('/source/catalog'), api('/source/config')]);
    srcCatalog = Array.isArray(catalog) ? catalog : [];
    srcActive = Object.fromEntries((state.sources || []).map(item => [item.framework, item.base || '']));
    renderSources();
  } catch { $('srcs-hint').textContent = typeof tr === 'function' ? tr('web_src_load_err', 'Could not load the source catalog.') : 'Could not load the source catalog.'; }
}
$('srcs-q').addEventListener('input', () => { srcShown = SRC_PAGE; renderSources(); });
function renderSources(){
  const q = $('srcs-q').value.trim().toLowerCase();
  const all = (srcCatalog || []).filter(s => !q || (s.name || '').toLowerCase().includes(q));
  const rows = all.slice(0, srcShown), total = (srcCatalog || []).length;
  const fmt = (k, d, ...a) => (typeof tr === 'function' ? tr(k, d) : d).replace(/\{(\d+)\}/g, (_, i) => a[i]);
  $('srcs-hint').textContent = q ? fmt('web_src_match_summary', '{0} of {1} match “{2}” · showing {3}', all.length, total, $('srcs-q').value.trim(), rows.length)
    : fmt('web_src_total_summary', '{0} sources in the catalog · showing {1}', total, rows.length);
  const rmLbl = typeof tr === 'function' ? tr('web_src_remove', 'Remove') : 'Remove';
  const swapLbl = typeof tr === 'function' ? tr('web_src_use_instead', 'Use instead') : 'Use instead';
  const useLbl = typeof tr === 'function' ? tr('web_src_use', 'Use source') : 'Use source';
  const emptyLbl = typeof tr === 'function' ? tr('web_src_no_matches', 'No matches') : 'No matches';
  $('srcs-list').innerHTML = rows.map(s => {
    const active = srcActive[s.framework] === s.base.replace(/\/$/, '');
    return `<div class="result"><div class="t">${esc(s.name)}</div><div class="m"><span class="src">${esc(s.framework || '')}</span>
      ${s.lang ? `<span>${esc(s.lang)}</span>` : ''}<button class="play" data-source-action="${active ? 'remove' : 'save'}"
      data-fw="${esc(s.framework || '')}" data-base="${encodeURIComponent(s.base || '')}">${active ? rmLbl : (srcActive[s.framework] ? swapLbl : useLbl)}</button></div></div>`;
  }).join('') || `<div class="empty">${esc(emptyLbl)}</div>`;
  if (all.length > rows.length) {
    const more = document.createElement('button'); more.className = 'quick-btn';
    more.textContent = fmt('web_src_show_more', 'Show {0} more of {1}', Math.min(SRC_PAGE, all.length - rows.length), all.length - rows.length);
    more.onclick = () => { srcShown += SRC_PAGE; renderSources(); }; $('srcs-list').append(more);
  }
  $('srcs-list').querySelectorAll('[data-source-action]').forEach(button => button.onclick = async () => {
    const action = button.dataset.sourceAction, framework = button.dataset.fw;
    if (action === 'save' && srcActive[framework] && !confirm(typeof tr === 'function' ? tr('web_src_replace_confirm', 'Replace the active source for this framework?') : 'Replace the active source for this framework?')) return;
    button.disabled = true;
    try {
      await apiFormMutation('/source/config', {action, framework, base:decodeURIComponent(button.dataset.base || '')});
      toast(action === 'remove' ? (typeof tr === 'function' ? tr('web_src_removed', 'Source removed') : 'Source removed') : (typeof tr === 'function' ? tr('web_src_activated', 'Source activated') : 'Source activated')); await loadSources();
    } catch (error) { toast(error.message || (typeof tr === 'function' ? tr('web_src_update_err', 'Could not update source') : 'Could not update source')); button.disabled = false; }
  });
}
