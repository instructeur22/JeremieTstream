'use strict';

// Empty catalog placeholders share the real card geometry and never start requests.
const BROWSE_POLL_MS = 300;
const BROWSE_POLL_LIMIT = 180;
function browseLoadingHtml(kind = 'poster', count = 8){
  const safeKind = ['poster', 'square', 'video', 'row'].includes(kind) ? kind : 'poster';
  const cards = Array.from({length:Math.max(1, Math.min(12, count))}, () =>
    `<div class="browse-skeleton browse-skeleton-${safeKind}" aria-hidden="true"><div class="browse-skeleton-art"></div><div class="browse-skeleton-copy"><i></i><i></i></div></div>`).join('');
  return `<div class="browse-loading-status" role="status"><span class="sr-only">${typeof tr === 'function' ? tr('web_cx_loading_content', 'Loading content…') : 'Loading content…'}</span></div>${cards}`;
}
function setBrowseBusy(target, loading){ $(target)?.setAttribute('aria-busy', String(Boolean(loading))); }
function failBrowse(target, hint, message){
  setBrowseBusy(target, false);
  if ($(target)?.querySelector('.browse-skeleton')) $(target).innerHTML = `<div class="empty">${esc(message)}</div>`;
  $(hint).textContent = message;
}

function showComicLoadFailure(state) {
  if (state.loading || !state.load_message) return false;
  const status = $('cx-progress');
  status.textContent = state.load_message;
  if (state.publisher_url) {
    const link = document.createElement('a');
    link.href = state.publisher_url;
    link.target = '_blank';
    link.rel = 'noopener noreferrer';
    link.textContent = typeof tr === 'function' ? tr('web_cx_open_publisher', 'Open publisher website') : 'Open publisher website';
    status.append(' ', link);
  } else {
    // The series may be on another installed source (comics.js).
    const find = document.createElement('button');
    find.className = 'more';
    find.textContent = typeof tr === 'function' ? tr('web_cx_find_others', 'Find on other sources') : 'Find on other sources';
    find.onclick = () => findComicElsewhere();
    status.append(' ', find);
  }
  $('cx-pages').replaceChildren();
  return true;
}

function showComicCatalogStatus(state) {
  const hint = $('cx-hint');
  if (state.loading || !state.source_unavailable || state.results?.length) {
    hint.textContent = state.loading ? (typeof tr === 'function' ? tr('web_cx_loading', 'Loading comics…') : 'Loading comics…') : `${(state.results || []).length} ${typeof tr === 'function' ? tr('web_cx_results', 'results.') : 'results.'}`;
    return;
  }
  hint.textContent = typeof tr === 'function' ? tr('web_cx_rac_unavailable', 'ReadAllComics is unavailable. ') : 'ReadAllComics is unavailable. ';
  const button = document.createElement('button');
  button.className = 'more';
  button.textContent = typeof tr === 'function' ? tr('web_cx_search_all', 'Search all sources') : 'Search all sources';
  button.onclick = () => {
    $('cx-source').value = 'all';
    runComics(true);
  };
  hint.append(button);
}
