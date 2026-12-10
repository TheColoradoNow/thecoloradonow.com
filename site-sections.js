(function () {
  // Set to true to restore Opinion on the public website.
  const OPINION_ENABLED = false;
  if (OPINION_ENABLED) return;
  const style = document.createElement('style');
  style.textContent = 'a[href="opinion.html"],a[href="/opinion.html"],a[href="tag.html?tag=opinion"]{display:none!important}';
  document.head.appendChild(style);
  const isOpinionPage = /\/opinion\.html$/.test(location.pathname);
  const isOpinionTag = /\/tag\.html$/.test(location.pathname) && new URLSearchParams(location.search).get('tag') === 'opinion';
  if (isOpinionPage || isOpinionTag) location.replace('index.html');
})();
