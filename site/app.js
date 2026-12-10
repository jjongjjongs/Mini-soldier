// 다운로드 버튼에 최신 APK 주소 · 버전 · 크기 · 날짜를 채워요 (GitHub 릴리스 "game-latest").
// 실패하면 버튼은 릴리스 페이지로 그대로 연결돼요.
const REPO = "jjongjjongs/Mini-soldier";
const TAG = "game-latest";
(async () => {
  try {
    const r = await fetch(`https://api.github.com/repos/${REPO}/releases/tags/${TAG}`);
    if (!r.ok) return;
    const rel = await r.json();
    const apks = (rel.assets || []).filter(a => a.name.endsWith(".apk"));
    const apk = apks.find(a => a.name.startsWith("minisoldier-")) || apks[0];
    if (!apk) return;
    const m = /\(([\d.]+)\)/.exec(rel.name || "");
    const ver = m ? "v" + m[1] : "";
    const mb = Math.round(apk.size / 1048576);
    const d = new Date(rel.published_at || apk.updated_at);
    const date = `${d.getFullYear()}.${d.getMonth() + 1}.${d.getDate()}`;
    document.querySelectorAll(".js-apk").forEach(a => a.href = apk.browser_download_url);
    document.querySelectorAll(".js-ver").forEach(e => e.textContent = `${ver} · ${mb}MB`);
    document.querySelectorAll(".js-ver2").forEach(e => e.textContent = ver);
    document.querySelectorAll(".js-size").forEach(e => e.textContent = `${mb}MB`);
    document.querySelectorAll(".js-date").forEach(e => e.textContent = date);
    document.querySelectorAll(".js-file").forEach(e => e.textContent = apk.name);
  } catch (e) { /* 오프라인 등: 기본 링크 유지 */ }
})();

// 문의 양식 (구글 설문지) 주소. 비어 있으면 버튼이 "준비 중"으로 보여요.
const INQUIRY_FORM_URL = 'https://docs.google.com/forms/d/e/1FAIpQLSeMplXmfuDh-Q40MkcNpikEpTNV84_nyirVIwIizUKGMc2w8Q/viewform';
(function(){
  const b = document.getElementById('iq-btn'); if(!b) return;
  if(INQUIRY_FORM_URL){ b.href = INQUIRY_FORM_URL; }
  else { b.textContent = '준비 중'; b.classList.add('off'); b.removeAttribute('href'); }
})();
