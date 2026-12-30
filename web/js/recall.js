'use strict';
let recallGeneration = 0;
async function searchRecall(event) {
  event?.preventDefault();
  const generation = ++recallGeneration;
  const query = $('recall-query').value.trim();
  $('recall-results').replaceChildren();
  if (!query) return;
  $('recall-status').textContent = typeof tr === 'function' ? tr('web_recall_searching', 'Searching your library…') : 'Searching your library…';
  try {
    const data = await api('/recall?' + new URLSearchParams({q: query}));
    if (generation !== recallGeneration) return;
    const rows = [...(data.docs || []).map(row => ({...row, type:'doc'})), ...(data.moments || []).map(row => ({...row, type:'moment'}))];
    const matchesLbl = typeof tr === 'function' ? tr('web_recall_matches', 'matches') : 'matches';
    const libLbl = typeof tr === 'function' ? tr('web_recall_library', 'Your library') : 'Your library';
    $('recall-status').textContent = rows.length ? `${rows.length} ${matchesLbl} · ${data.constraints?.summary || libLbl}` : (typeof tr === 'function' ? tr('web_recall_empty', 'No matches yet. Import media or captions, then try another phrase.') : 'No matches yet. Import media or captions, then try another phrase.');
    for (const row of rows) {
      const item = document.createElement('div'); item.className = 'file';
      const copy = document.createElement('div'); copy.className = 'n';
      const title = document.createElement('strong'); title.textContent = row.title || (typeof tr === 'function' ? tr('web_recall_untitled', 'Untitled') : 'Untitled'); copy.append(title);
      const detail = document.createElement('p'); detail.className = 'hint'; detail.textContent = [row.clock, row.snippet].filter(Boolean).join(' · '); copy.append(detail);
      const play = document.createElement('button'); play.type = 'button'; play.textContent = row.type === 'moment' ? (typeof tr === 'function' ? tr('web_recall_play_moment', 'Play this moment') : 'Play this moment') : (typeof tr === 'function' ? tr('web_recall_play_app', 'Play on JeremieTstream') : 'Play on JeremieTstream');
      play.disabled = row.type === 'doc' && !row.playable;
      play.onclick = async () => { play.disabled = true; try { await apiFormMutation('/recall/play', {[row.type]:row.id}); toast(typeof tr === 'function' ? tr('web_recall_playing_app', 'Playing on JeremieTstream') : 'Playing on JeremieTstream'); } catch (error) { toast(error.message); } finally { play.disabled = false; } };
      item.append(copy, play); $('recall-results').append(item);
    }
  } catch (error) { if (generation === recallGeneration) $('recall-status').textContent = error.message; }
}
$('recall-form').addEventListener('submit', searchRecall);
