let htmlTemplate = #"""
<!doctype html><html><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<style>
  :root{
    --bg:#ececec; --panel:#ffffff; --ink:#1d1d1f; --muted:#86868b; --line:#dcdcdc;
    --accent:#0a72ff; --code-bg:#f2f2f4; --hover:#f0f0f2; --hair:rgba(0,0,0,.08); --danger:#e0384e;
  }
  @media (prefers-color-scheme: dark){
    :root{ --bg:#232326; --panel:#2b2b2f; --ink:#f2f2f5; --muted:#98989f; --line:#3a3a40;
           --accent:#4c93ff; --code-bg:#1c1c20; --hover:#34343a; --hair:rgba(255,255,255,.08); --danger:#ff5f6d; }
  }
  *{box-sizing:border-box}
  html,body{margin:0;height:100%;
    font:13px/1.5 -apple-system,BlinkMacSystemFont,'SF Pro Text',system-ui,sans-serif;
    background:var(--bg);color:var(--ink);-webkit-font-smoothing:antialiased}
  .wrap{display:flex;flex-direction:column;height:100vh}

  /* nav bar */
  header{display:flex;align-items:center;gap:8px;height:44px;padding:0 10px;-webkit-app-region:drag}
  header .mid{flex:1;text-align:center;font-size:13px;font-weight:600;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
  header .nav{-webkit-app-region:no-drag;appearance:none;border:0;background:transparent;color:var(--accent);
    font-size:13px;font-weight:500;cursor:pointer;padding:6px 8px;border-radius:7px;min-width:58px;white-space:nowrap}
  header .nav:hover{background:var(--hover)}
  header .nav.r{text-align:right} header .nav.l{text-align:left}
  header .nav.mut{color:var(--muted)} header .nav.strong{font-weight:600}
  header .plus{-webkit-app-region:no-drag;appearance:none;border:0;background:transparent;color:var(--accent);
    font-size:20px;font-weight:300;cursor:pointer;line-height:1;padding:2px 8px;border-radius:7px}
  header .plus:hover{background:var(--hover)}
  .spring{flex:1}

  main{flex:1;overflow:auto;background:var(--panel);margin:0 12px;border:.5px solid var(--line);border-radius:12px}
  main.pad{padding:16px 18px 20px}
  main::-webkit-scrollbar{width:9px}
  main::-webkit-scrollbar-thumb{background:rgba(140,140,150,.4);border-radius:9px;border:2px solid transparent;background-clip:content-box}

  /* home list */
  .list{padding:4px 0}
  .row{display:flex;align-items:center;gap:10px;padding:11px 16px;cursor:pointer;border-bottom:.5px solid var(--line)}
  .row:last-child{border-bottom:0}
  .row:hover{background:var(--hover)}
  .row .ic{width:30px;height:30px;border-radius:7px;background:var(--code-bg);display:flex;align-items:center;justify-content:center;font-size:15px;flex:0 0 auto}
  .row .tx{flex:1;min-width:0}
  .row .tt{font-weight:600;font-size:13.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
  .row .pv{color:var(--muted);font-size:12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;margin-top:1px}
  .row .chev{color:var(--muted);font-size:16px;flex:0 0 auto}
  .row .cat{font-size:10px;font-weight:600;color:var(--muted);background:var(--code-bg);border:.5px solid var(--line);
    padding:2px 8px;border-radius:999px;flex:0 0 auto;white-space:nowrap}
  .row .tags{display:flex;flex-wrap:wrap;gap:4px;margin-top:4px}
  .row .tag{font-size:10px;color:var(--accent);background:var(--code-bg);padding:1px 6px;border-radius:5px;white-space:nowrap;border:.5px solid transparent}
  .cdot{display:inline-block;width:7px;height:7px;border-radius:50%;margin-right:5px;vertical-align:middle}
  .chips.ntop{position:sticky;top:0;background:var(--panel);z-index:2;border-bottom:.5px solid var(--line);
    padding:8px 12px;flex-wrap:wrap;overflow-x:visible;row-gap:6px}
  .chip .cc{opacity:.65;font-weight:700;font-size:10px;margin-left:2px}
  .chip.active .cc{opacity:.85}
  .empty{color:var(--muted);text-align:center;padding:40px 20px;font-size:13px}
  .empty.loading{padding:24px;letter-spacing:3px;opacity:.6}
  .chip.runchip{margin-left:auto}
  .row.run .tt{font-weight:500}
  .more{color:var(--accent);text-align:center;padding:12px;font-size:12.5px;font-weight:600;cursor:pointer}
  .more:hover{opacity:.8}

  /* rendered markdown */
  h1.md{font-size:17px;font-weight:600;margin:0 0 10px}
  h2.md{font-size:13.5px;font-weight:600;margin:18px 0 6px}
  h2.md::before{content:"";display:block;height:.5px;background:var(--line);margin-bottom:9px}
  h3.md{font-size:12.5px;font-weight:600;margin:13px 0 4px;color:var(--muted)}
  p{margin:6px 0} ul{margin:6px 0;padding-left:18px} li{margin:3px 0}
  hr{border:0;border-top:.5px solid var(--line);margin:14px 0}
  code{background:var(--code-bg);padding:1px 5px;border-radius:5px;font:11.5px/1.4 ui-monospace,SFMono-Regular,Menlo,monospace}
  pre{background:var(--code-bg);border:.5px solid var(--line);border-radius:8px;padding:10px 12px;overflow-x:auto;margin:8px 0}
  pre code{background:none;padding:0;font-size:11.5px;color:var(--ink)}
  blockquote{margin:9px 0;padding:2px 0 2px 12px;border-left:2px solid var(--line);color:var(--muted)}
  a{color:var(--accent);text-decoration:none} strong{font-weight:600}

  /* editor */
  .edit{display:flex;flex-direction:column;height:100%}
  .edit textarea{flex:1;width:100%;resize:none;border:0;outline:0;background:transparent;color:var(--ink);
    padding:16px 18px;font:12.5px/1.6 ui-monospace,SFMono-Regular,Menlo,monospace;-webkit-app-region:no-drag}
  .hint{color:var(--muted);font-size:11px;padding:6px 18px;border-top:.5px solid var(--line);display:flex;align-items:center}
  .hint .del{margin-left:auto;color:var(--danger);cursor:pointer;font-weight:500}
  .nminput{margin:14px 18px 2px;padding:9px 12px;border:.5px solid var(--line);border-radius:9px;
    background:var(--code-bg);color:var(--ink);font-size:14px;font-weight:600;outline:none;-webkit-app-region:no-drag}
  .nminput:focus{border-color:var(--accent)}
  /* markdown formatting toolbar */
  .mdbar{display:flex;align-items:center;gap:1px;padding:7px 12px;border-bottom:.5px solid var(--line);
    overflow-x:auto;-webkit-app-region:no-drag}
  .mdbar::-webkit-scrollbar{display:none}
  .mdbar button{flex:0 0 auto;appearance:none;border:0;background:transparent;color:var(--ink);
    min-width:30px;height:28px;border-radius:7px;font-size:13px;cursor:pointer;padding:0 8px;line-height:1}
  .mdbar button:hover{background:var(--hover)}
  .mdbar button b{font-weight:800} .mdbar button i{font-style:italic;font-family:Georgia,serif}
  .mdbar .sep{width:1px;height:18px;background:var(--line);margin:0 5px;flex:0 0 auto}

  /* clipboard */
  .chips{display:flex;gap:6px;padding:8px 12px 6px;overflow-x:auto}
  .chips::-webkit-scrollbar{display:none}
  .chip{flex:0 0 auto;border:.5px solid var(--line);background:var(--code-bg);color:var(--muted);
    padding:4px 11px;border-radius:999px;font-size:11.5px;font-weight:600;cursor:pointer;white-space:nowrap}
  .chip.active{background:var(--accent);border-color:var(--accent);color:#fff}
  .daterow{font-size:10.5px;font-weight:700;color:var(--muted);text-transform:uppercase;letter-spacing:.5px;padding:13px 16px 5px}
  .clip{display:flex;gap:10px;align-items:flex-start;padding:10px 14px;border-bottom:.5px solid var(--line);cursor:pointer}
  .clip:last-child{border-bottom:0}
  .clip:hover{background:var(--hover)}
  .clip .cbody{flex:1;min-width:0}
  .badge{display:inline-block;font-size:9px;font-weight:700;letter-spacing:.4px;padding:2px 6px;border-radius:5px;
    background:var(--code-bg);color:var(--muted);text-transform:uppercase;margin-bottom:5px}
  .badge.link{color:#0a72ff} .badge.code{color:#a855f7} .badge.path{color:#0ea5a5}
  .badge.image{color:#e0873a} .badge.video{color:#e0384e} .badge.file{color:#7d8797} .badge.text{color:#7d8797}
  .badge.email{color:#0a72ff} .badge.phone{color:#22a06b} .badge.color{color:#e0873a} .badge.ip{color:#7c7cff} .badge.error{color:#e0384e}
  .badge.pdf{color:#d4380d}
  .cnt{display:inline-block;margin-left:6px;font-size:9.5px;font-weight:700;padding:2px 6px;border-radius:999px;
    background:var(--accent);color:#fff;vertical-align:top}
  .swatch{width:42px;height:42px;border-radius:9px;border:.5px solid var(--line);flex:0 0 auto}
  .search{margin:2px 12px 4px;padding:7px 11px;border:.5px solid var(--line);border-radius:9px;
    background:var(--code-bg);color:var(--ink);font-size:12.5px;outline:none}
  .search:focus{border-color:var(--accent)}
  .clip .star{color:var(--muted);font-size:14px;padding:0 3px;line-height:1.3;align-self:flex-start;cursor:pointer}
  .clip .star.on{color:#f0a500}
  .prev{font-size:12.5px;color:var(--ink);white-space:pre-wrap;word-break:break-word;
    display:-webkit-box;-webkit-line-clamp:4;-webkit-box-orient:vertical;overflow:hidden}
  .prev.mono{font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:11px;background:var(--code-bg);
    padding:8px 10px;border-radius:7px;-webkit-line-clamp:6;line-height:1.45}
  .prev.linkish{color:var(--accent)}
  .clip img.thumb{max-width:130px;max-height:84px;border-radius:7px;border:.5px solid var(--line);display:block}
  .cmeta{font-size:10.5px;color:var(--muted);margin-top:4px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
  .clip .x{color:var(--muted);font-size:15px;align-self:flex-start;padding:0 4px;line-height:1.2}
  .clip .x:hover{color:var(--danger)}
  .ficon{width:42px;height:42px;border-radius:9px;background:var(--code-bg);display:flex;align-items:center;justify-content:center;font-size:20px;flex:0 0 auto}

  /* embedded attachments in notes */
  .imgblock{margin:10px 0;text-align:center}
  .imgblock img{max-width:100%;max-height:340px;border-radius:9px;border:.5px solid var(--line);cursor:zoom-in}
  .imgblock video{max-width:100%;max-height:340px;border-radius:9px;border:.5px solid var(--line);background:#000}
  .imgblock.shot.vid{position:relative;display:inline-block;cursor:pointer}
  .imgblock.shot.vid img{cursor:pointer}
  .shotthumb{position:relative;flex:0 0 auto}
  .playbadge{position:absolute;right:6px;bottom:6px;width:20px;height:20px;border-radius:50%;background:rgba(0,0,0,.62);
    color:#fff;font-size:9px;display:flex;align-items:center;justify-content:center;padding-left:1px}
  .playbadge.big{right:auto;left:50%;top:50%;bottom:auto;transform:translate(-50%,-50%);width:54px;height:54px;font-size:22px;background:rgba(0,0,0,.55)}
  .cmeta.snote{color:var(--accent);white-space:normal;overflow:hidden;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical}
  .snotebox{margin-top:14px}
  .snotelbl{font-size:10px;font-weight:700;letter-spacing:.5px;text-transform:uppercase;color:var(--muted);margin:0 2px 6px}
  .snotebox textarea{width:100%;min-height:150px;resize:vertical;box-sizing:border-box;border:.5px solid var(--line);
    border-radius:10px;background:var(--code-bg);color:var(--ink);outline:0;padding:11px 13px;
    font:13px/1.55 ui-monospace,SFMono-Regular,Menlo,monospace}
  .snotebox textarea:focus{border-color:var(--accent)}
  img.embinl{max-height:200px;max-width:100%;border-radius:7px;border:.5px solid var(--line);vertical-align:middle;cursor:zoom-in}
  video.embinl{max-height:240px;max-width:100%;border-radius:7px;border:.5px solid var(--line);background:#000}
  .pdfblock{margin:10px 0;border:.5px solid var(--line);border-radius:10px;overflow:hidden;background:var(--code-bg)}
  .pdfhead{display:flex;align-items:center;gap:7px;padding:8px 11px;font-size:12.5px;font-weight:600}
  .pdfhead .pact{appearance:none;border:0;background:transparent;color:var(--accent);font-size:11.5px;
    font-weight:600;cursor:pointer;padding:3px 7px;border-radius:6px}
  .pdfhead .pact:hover{background:var(--hover)}
  .pdfblock embed{width:100%;height:420px;border:0;border-top:.5px solid var(--line);background:#555}
  a.al{cursor:pointer}
  a.wl{cursor:pointer;background:var(--code-bg);padding:1px 6px;border-radius:6px;font-weight:600;
    border:.5px solid var(--line)}
  a.wl.miss{color:var(--muted);border-style:dashed}
  .backlinks{margin-top:18px;padding-top:10px;border-top:.5px solid var(--line)}
  .backlinks .bt{font-size:10.5px;font-weight:700;color:var(--muted);text-transform:uppercase;letter-spacing:.5px;margin-bottom:5px}
  .backlinks a{display:inline-block;margin:2px 6px 2px 0;cursor:pointer}

  /* list metadata */
  .row .when{font-size:10.5px;color:var(--muted);flex:0 0 auto;white-space:nowrap}
  .row .pin{font-size:11px;flex:0 0 auto}

  /* clip action chips (path / file / open / reveal) */
  .cacts{display:flex;gap:4px;margin-top:6px}
  .cacts button{appearance:none;border:.5px solid var(--line);background:var(--panel);color:var(--accent);
    font-size:10px;font-weight:600;cursor:pointer;padding:2px 8px;border-radius:999px}
  .cacts button:hover{background:var(--hover)}

  /* full-height layout while printing to PDF */
  html.pdfmode, .pdfmode body{height:auto}
  .pdfmode .wrap{height:auto}
  .pdfmode main{overflow:visible;height:auto;margin:0;border:0;border-radius:0}
  .pdfmode header,.pdfmode footer,.pdfmode #toast{display:none}
  .pdfmode .pdfblock embed{display:none}

  /* copy toast */
  #toast{position:fixed;left:50%;bottom:16px;transform:translate(-50%,20px);opacity:0;pointer-events:none;
    display:flex;align-items:center;gap:10px;max-width:82%;padding:9px 13px;border-radius:12px;
    background:var(--panel);border:.5px solid var(--line);box-shadow:0 8px 26px rgba(0,0,0,.28);
    transition:opacity .18s ease,transform .18s ease;z-index:50}
  #toast.show{opacity:1;transform:translate(-50%,0)}
  #toast .ticon{width:26px;height:26px;border-radius:6px;background:var(--code-bg);display:flex;align-items:center;
    justify-content:center;font-size:14px;flex:0 0 auto;overflow:hidden}
  #toast .ticon img.thumb{max-width:26px;max-height:26px;border:0;border-radius:5px}
  #toast .ticon .swatch,#toast .ticon .ficon{width:26px;height:26px;border-radius:6px;font-size:14px}
  #toast .tt{font-size:11px;font-weight:700;color:var(--accent);text-transform:uppercase;letter-spacing:.3px}
  #toast .ts{font-size:12px;color:var(--ink);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:340px}


  /* ---------- home (2.0.1 redesign): switcher + search, one category row, quiet list, footer ---------- */
  .wrap.home main{margin:0;border:0;border-radius:0;background:transparent}
  .wrap.home main::-webkit-scrollbar-thumb{background:transparent}
  .wrap.home main:hover::-webkit-scrollbar-thumb{background:rgba(140,140,150,.35);background-clip:content-box}
  .wrap.home header{height:48px;padding:0 8px 0 12px;gap:4px}
  .lsw{-webkit-app-region:no-drag;appearance:none;border:0;background:transparent;color:var(--ink);cursor:pointer;
    display:flex;align-items:center;gap:8px;padding:6px 8px;border-radius:8px;font:600 13px/1 -apple-system,system-ui,sans-serif;min-width:0}
  .lsw:hover,.lsw.open{background:var(--hover)}
  .lsw .av{width:20px;height:20px;border-radius:6px;background:var(--accent);color:#fff;display:flex;align-items:center;
    justify-content:center;font-size:11px;font-weight:700;flex:0 0 auto}
  .lsw .nm{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
  .lsw .sub{color:var(--muted);font-weight:500}
  .lsw svg{flex:0 0 auto;color:var(--muted)}
  .ib{-webkit-app-region:no-drag;appearance:none;border:0;background:transparent;color:var(--muted);cursor:pointer;
    width:32px;height:32px;border-radius:8px;display:flex;align-items:center;justify-content:center;flex:0 0 auto}
  .ib:hover{background:var(--hover);color:var(--ink)}
  .ib:focus-visible,.lsw:focus-visible,.tab:focus-visible,.fbtn:focus-visible{outline:2px solid var(--accent);outline-offset:1px}
  .menu{position:fixed;z-index:60;min-width:220px;max-height:340px;overflow:auto;padding:4px;border-radius:10px;
    background:var(--panel);border:.5px solid var(--line);box-shadow:0 12px 32px rgba(0,0,0,.35)}
  .menu .mi{display:flex;align-items:center;gap:8px;padding:6px 8px;border-radius:6px;cursor:pointer;font-size:13px;white-space:nowrap}
  .menu .mi:hover{background:var(--accent);color:#fff}
  .menu .mi:hover .n,.menu .mi:hover .ck{color:#fff}
  .menu .mi .n{margin-left:auto;color:var(--muted);font-size:11.5px;font-variant-numeric:tabular-nums}
  .menu .mi .ck{width:12px;color:var(--accent);font-size:12px}
  .menu .mh{padding:6px 8px 2px;font-size:11px;color:var(--muted)}
  .menu .ms{height:.5px;background:var(--line);margin:4px 6px}
  .menu .mi.dis{color:var(--muted);cursor:default}
  .menu .mi.dis:hover{background:transparent;color:var(--muted)}
  .qbox{position:relative;margin:0 16px 8px}
  .qbox svg{position:absolute;left:11px;top:50%;transform:translateY(-50%);color:var(--muted);pointer-events:none}
  .qbox input{width:100%;height:32px;padding:0 12px 0 32px;border:.5px solid var(--line);border-radius:8px;
    background:var(--code-bg);color:var(--ink);font-size:13px;outline:none}
  .qbox input:focus{border-color:var(--accent);box-shadow:0 0 0 3px rgba(76,147,255,.18)}
  .hhead{position:sticky;top:0;z-index:3;background:var(--bg);padding-top:0}
  .tabrow{display:flex;align-items:center;gap:4px;padding:0 12px 8px 16px;border-bottom:.5px solid var(--line)}
  .tabs{display:flex;align-items:center;gap:4px;overflow-x:auto;scrollbar-width:none;flex:1;min-width:0;
    -webkit-mask-image:linear-gradient(90deg,#000 calc(100% - 24px),transparent)}
  .tabs::-webkit-scrollbar{display:none}
  .tab{appearance:none;border:0;background:transparent;color:var(--muted);flex:0 0 auto;cursor:pointer;
    height:24px;padding:0 8px;border-radius:6px;font-size:12px;font-weight:500;display:flex;align-items:center;gap:6px;white-space:nowrap}
  .tab:hover{color:var(--ink);background:var(--hover)}
  .tab.on{color:var(--ink);background:var(--hover);font-weight:600}
  .tab .d{width:6px;height:6px;border-radius:50%}
  .tab .n{font-size:11px;color:var(--muted);font-variant-numeric:tabular-nums}
  .tab.more{flex:0 0 auto}
  .nl{padding:4px 8px 8px}
  .nr{display:grid;grid-template-columns:8px 1fr auto;column-gap:10px;row-gap:2px;align-items:baseline;
    padding:8px 8px;border-radius:8px;cursor:pointer}
  .nr:hover{background:var(--hover)}
  .nr.sel{background:rgba(76,147,255,.16)}
  .nr .d{width:6px;height:6px;border-radius:50%;align-self:center;grid-row:1}
  .nr .t{font-size:13px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
  .nr .w{font-size:11px;color:var(--muted);font-variant-numeric:tabular-nums;white-space:nowrap}
  .nr .s{grid-column:2 / 4;font-size:12px;color:var(--muted);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
  .nr .w svg{vertical-align:-1px;margin-right:4px;color:var(--muted)}
  .nh{padding:12px 16px 4px;font-size:11px;color:var(--muted)}
  .wrap.home footer{padding:8px 12px;border-top:.5px solid var(--line);gap:4px}
  .fbtn{appearance:none;border:0;background:transparent;color:var(--muted);cursor:pointer;height:28px;padding:0 10px;
    border-radius:7px;font-size:12.5px;font-weight:500;display:flex;align-items:center;gap:6px}
  .fbtn:hover{background:var(--hover);color:var(--ink)}
  .fbtn .bd{min-width:16px;height:16px;padding:0 5px;border-radius:8px;background:#ff9f0a;color:#1d1d1f;font-size:10.5px;
    font-weight:700;display:flex;align-items:center;justify-content:center}
  .fbtn.pri{background:var(--accent);color:#fff;font-weight:600}
  .fbtn.pri:hover{filter:brightness(1.08);background:var(--accent);color:#fff}
  @media (prefers-reduced-motion: no-preference){ .menu{animation:mi .12s ease-out} @keyframes mi{from{opacity:0;transform:translateY(-4px)}} }
  footer{display:flex;align-items:center;gap:2px;padding:7px 10px 9px}
  .btn{appearance:none;border:0;background:transparent;color:var(--accent);
    padding:6px 9px;border-radius:7px;font-size:12.5px;font-weight:500;cursor:pointer}
  .btn:hover{background:var(--hover)} .btn.mut{color:var(--muted)}
</style></head>
<body><div class="wrap">
  <header id="bar" ondblclick="send('open-app')" title="Double-click to open the full app"></header>
  <main id="app"></main>
  <footer id="foot"></footer>
  <div id="toast"></div>
</div>
<script>
  // The page is built ONCE and stays alive. NOTES is a slim index (no bodies) of ordinary notes;
  // a note's body arrives via __body() when it is opened, run logs are paged in via __runsPage(),
  // and the clipboard / screen lists via __clips() / __screens() when those tabs open.
  let NOTES = /*__NOTES__*/;
  let CLIPS = [], SCREENS = [], clipsLoaded=false, screensLoaded=false;
  let view = 'home';           // home | note | edit | clips | screens | screen | runs
  let active = 0;              // index into NOTES, or -1 when a run log is open (see curRun)
  let curRun = null;           // the open run log's index entry (bodies attach to entries as .body)
  let noteBack = 'home';       // where ‹ from a note goes: home | runs
  let draft = null;
  let noteFilter = 'All';
  let noteSearch = '';
  let clipFilter = 'all';
  let clipSearch = '';
  let screenFilter = 'all';
  let screenSearch = '';
  let curScreen = null;

  function cur(){ return (active<0 ? curRun : NOTES[active]) || {name:'',title:'',body:''}; }
  function indexOf(name){ return NOTES.findIndex(function(n){return n.name===name;}); }
  // ---------- commands from the app (window.__*) ----------
  // Switch view for a fresh open of the popover. Lists are re-fetched lazily so they're always current.
  function __show(cmd){
    cmd=cmd||{}; clipsLoaded=false; screensLoaded=false; noteSearch=''; clipSearch=''; screenSearch='';
    searchNames=null; draft=null; curRun=null; noteBack='home';
    const v=cmd.view||'home';
    if(v==='new'){ draft={name:'',body:'',isNew:true}; view='edit'; }
    else if(v==='edit' && cmd.draft && cmd.draft.body!==undefined){
      draft={name:cmd.draft.name||'', body:cmd.draft.body||'', isNew:!!cmd.draft.isNew};
      const i=indexOf(draft.name); if(!draft.isNew && i>=0) active=i;
      view='edit';
    }
    else if(v==='note' && cmd.name){ openNamed(cmd.name); return; }
    else { view=v; if(view==='note' && !cur().name) view='home'; }
    route();
  }
  // The app re-indexed the folder: swap in the new list, keep bodies we already hold, keep our place.
  function __setNotes(list, changed){
    const old={}; NOTES.forEach(function(n){ old[n.name]=n; });
    const ch={}; (changed||[]).forEach(function(n){ ch[n]=1; });
    const curName=cur().name;
    NOTES=list.map(function(n){ const o=old[n.name]; if(o && o.body!==undefined && !ch[n.name]) n.body=o.body; return n; });
    if(active>=0){ const i=indexOf(curName); active=i>=0?i:0; }
    else if(curRun && ch[curRun.name]) { delete curRun.body; }
    if(view==='home') route();
    else if(view==='note'){ if(active>=0 && indexOf(curName)<0){ goHome(); } else if(cur().body===undefined) route(); }
    // editing / clips / screens / runs: leave the screen alone
  }
  function __body(r){
    const n = (active>=0 ? NOTES[indexOf(r.name)] : (curRun&&curRun.name===r.name?curRun:null)) || NOTES[indexOf(r.name)];
    if(!n) return;
    n.body=r.body; n.backlinks=r.backlinks||[];
    if(view==='note' && cur().name===r.name) route();
  }
  function ensureBody(n){ if(!n||n.body!==undefined) return true; send('body',{name:n.name}); return false; }
  // Open any note by file name — an ordinary note by index, or a run log as a detached entry.
  function openNamed(name){
    const i=indexOf(name);
    if(i>=0){ openNote(i); return; }
    curRun={name:name,title:name,body:undefined,run:true}; active=-1; noteBack='runs'; view='note'; route();
  }
  window.__show=__show; window.__setNotes=__setNotes; window.__body=__body;
  function send(action, extra){ try{ window.webkit.messageHandlers.bridge.postMessage(Object.assign({action:action}, extra||{})); }catch(e){} }
  function escHtml(s){ return (s||'').replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;'); }
  function titleOf(body){ const m=stripFM(body).split('\n').find(l=>/^#\s/.test(l.trim())); return m?m.trim().replace(/^#\s+/,''):'Untitled'; }
  // Remove a leading YAML frontmatter block (--- … ---) so it never shows in the note view or preview.
  function stripFM(body){
    const s=body||'';
    if(!/^---\s*\n/.test(s)) return s;
    const m=s.match(/^---\s*\n[\s\S]*?\n---\s*\n?/);
    return m ? s.slice(m[0].length) : s;
  }
  function firstText(body){
    const lines=stripFM(body).split('\n');
    for(let i=0;i<lines.length;i++){ let l=lines[i].trim();
      if(!l||/^#/.test(l)||l.indexOf('---')===0||l.indexOf('```')===0) continue;
      return l.replace(/[*`>#_\[\]]/g,'').replace(/\(([^)]+)\)/g,'').slice(0,90);
    } return 'No additional text';
  }
  function slugify(t){ return (t||'').toLowerCase().replace(/[^a-z0-9]+/g,'-').replace(/^-+|-+$/g,'') || 'note'; }
  function uniqueSlug(t){ let b=slugify(t), s=b, i=2; const names=NOTES.map(n=>n.name.toLowerCase());
    while(names.indexOf(s)>=0){ s=b+'-'+i; i++; } return s; }

  // ---------- attachments + wiki links ----------
  function assetUrl(n){ return 'cherry://asset/'+encodeURIComponent(n); }
  function isImgName(n){ return /\.(png|jpe?g|gif|heic|webp|tiff?|bmp|svg)$/i.test(n); }
  function isVidName(n){ return /\.(mp4|mov|m4v|webm|avi|mkv)$/i.test(n); }
  function noteIndexByRef(ref){
    const w=(ref||'').trim().toLowerCase();
    return NOTES.findIndex(n=>n.title.toLowerCase()===w||n.name.toLowerCase()===w);
  }
  function openWiki(ref){
    const i=noteIndexByRef(ref);
    if(i>=0){ openNote(i); return; }
    if(confirm('No note called “'+ref+'” yet. Create it?')){
      draft={name:'', body:'# '+ref+'\n\n', isNew:true, presetName:ref}; view='edit'; route();
      setTimeout(function(){ const nm=document.getElementById('nm'); if(nm){ nm.value=ref; } },0);
    }
  }
  function wikiLink(m,ref){
    const i=noteIndexByRef(ref);
    return '<a class="wl'+(i<0?' miss':'')+'" data-n="'+ref+'" onclick="openWiki(this.dataset.n)">'+ref+'</a>';
  }
  function inl(s){ return s
    .replace(/`([^`]+)`/g,function(m,c){return '<code>'+c+'</code>';})
    .replace(/!\[([^\]]*)\]\(assets\/([^)]+)\)/g,function(m,alt,f){
      if(isVidName(f)){ return '<video class="embinl" controls preload="metadata" src="'+assetUrl(f)+'"></video>'; }
      return '<img class="embinl" data-f="'+f+'" src="'+assetUrl(f)+'" onclick="send(\'open-asset\',{file:this.dataset.f})">'; })
    .replace(/!\[([^\]]*)\]\(([^)]+)\)/g,'<img class="embinl" src="$2">')
    .replace(/\*\*([^*]+)\*\*/g,'<strong>$1</strong>')
    .replace(/\[([^\]]+)\]\(assets\/([^)]+)\)/g,function(m,txt,f){
      return '<a class="al" data-f="'+f+'" onclick="send(\'open-asset\',{file:this.dataset.f})">📎 '+txt+'</a>'; })
    .replace(/\[([^\]]+)\]\(([^)]+)\)/g,'<a href="$2">$1</a>')
    .replace(/\[\[([^\[\]|]+)\]\]/g,wikiLink); }
  // Block-level attachment cards: a lone image gets a figure, a lone PDF an inline viewer.
  function attachBlock(line){
    let m=line.match(/^!?\[([^\]]*)\]\(assets\/([^)]+)\)\s*$/); if(!m) return null;
    const f=m[2], label=m[1]||f, ef=escHtml(f);
    if(isImgName(f)){
      return '<div class="imgblock"><img data-f="'+ef+'" src="'+assetUrl(f)+'" onclick="send(\'open-asset\',{file:this.dataset.f})"></div>';
    }
    if(isVidName(f)){
      return '<div class="imgblock"><video controls preload="metadata" src="'+assetUrl(f)+'"></video></div>';
    }
    const isPdf=/\.pdf$/i.test(f);
    let h='<div class="pdfblock"><div class="pdfhead">'+(isPdf?'📕':'📎')+' '+escHtml(label)+'<span class="spring"></span>'
      +'<button class="pact" data-f="'+ef+'" onclick="send(\'open-asset\',{file:this.dataset.f})">Open</button>'
      +'<button class="pact" data-f="'+ef+'" onclick="send(\'reveal-asset\',{file:this.dataset.f})">Reveal</button>'
      +'<button class="pact" data-f="'+ef+'" onclick="send(\'copy-asset-path\',{file:this.dataset.f});showToast(\'📎\',\'Copied\',\'Full path on clipboard\')">Path</button></div>';
    if(isPdf) h+='<embed src="'+assetUrl(f)+'" type="application/pdf">';
    return h+'</div>';
  }
  function md(src){
    const L=(src||'').split('\n'); let out=''; let i=0; let inList=false;
    const closeL=()=>{ if(inList){out+='</ul>';inList=false;} };
    while(i<L.length){ let line=L[i];
      if(line.trim().indexOf('```')===0){ closeL(); i++; let code='';
        while(i<L.length && L[i].trim().indexOf('```')!==0){ code+=L[i]+'\n'; i++; } i++;
        out+='<pre><code>'+escHtml(code.replace(/\n$/,''))+'</code></pre>'; continue; }
      const ab=attachBlock(line.trim()); if(ab){ closeL(); out+=ab; i++; continue; }
      if(/^#{1,6}\s/.test(line)){ closeL(); const m=line.match(/^(#{1,6})\s+(.*)$/); let lvl=m[1].length; if(lvl>3)lvl=3;
        out+='<h'+lvl+' class="md">'+inl(escHtml(m[2]))+'</h'+lvl+'>'; }
      else if(/^\s*---\s*$/.test(line)){ closeL(); out+='<hr>'; }
      else if(/^>\s?/.test(line)){ closeL(); let bq='';
        while(i<L.length && /^>\s?/.test(L[i])){ bq+=inl(escHtml(L[i].replace(/^>\s?/,'')))+'<br>'; i++; }
        out+='<blockquote>'+bq.replace(/<br>$/,'')+'</blockquote>'; continue; }
      else if(/^\s*[-*]\s+/.test(line)){ if(!inList){out+='<ul>';inList=true;} out+='<li>'+inl(escHtml(line.replace(/^\s*[-*]\s+/,'')))+'</li>'; }
      else if(line.trim()===''){ closeL(); }
      else { closeL(); out+='<p>'+inl(escHtml(line))+'</p>'; }
      i++;
    } closeL(); return out;
  }

  const bar=()=>document.getElementById('bar');
  const appEl=()=>document.getElementById('app');
  const foot=()=>document.getElementById('foot');

  function goHome(){ view='home'; draft=null; route(); }
  function goBack(){ if(noteBack==='runs'){ view='runs'; draft=null; route(); } else goHome(); }
  function openNote(i){ active=i; curRun=null; noteBack='home'; view='note'; route(); }
  function openEdit(){ const n=cur(); if(!ensureBody(n)) return; draft={name:n.name, body:n.body, isNew:false}; view='edit'; route(); }
  function addNote(){ draft={name:'', body:'', isNew:true}; view='edit'; route(); }
  function cancelEdit(){ draft=null; send('draft-clear'); view = (cur().name?'note':'home'); route(); }
  function saveEdit(){
    let body=document.getElementById('ta').value;
    let name=draft.name;
    if(draft.isNew){
      const typed=((document.getElementById('nm')||{}).value||'').trim();
      let title = typed || titleOf(body);
      if(!title || title==='Untitled'){ alert('Give the note a name first.'); const nm=document.getElementById('nm'); if(nm) nm.focus(); return; }
      // ensure the note opens with its name as an H1 title
      if(!/^#{1,6}\s/.test(body.trim())){ body='# '+title+(body.trim()?'\n\n'+body:'\n\n'); }
      name=uniqueSlug(title);
      NOTES.push({name:name,title:titleOf(body),body:body,preview:'',tags:[],category:'General',mtime:Date.now()/1000}); active=NOTES.length-1; curRun=null;
    } else {
      const title=titleOf(body);
      const i=indexOf(name);
      if(i>=0){ NOTES[i].body=body; NOTES[i].title=title; active=i; }
      else if(curRun && curRun.name===name){ curRun.body=body; curRun.title=title; }
    }
    send('save',{name:name, body:body});
    draft=null; view='note'; route();
    showToast('💾','Saved',name+'.md');
  }

  // ---------- draft safety net (nothing typed is ever lost) ----------
  function __snapDraft(){
    if(view!=='edit'||!draft) return null;
    const ta=document.getElementById('ta'); if(!ta) return null;
    const nm=document.getElementById('nm');
    return {name:(draft.isNew?((nm&&nm.value)||''):draft.name), body:ta.value, isNew:!!draft.isNew};
  }
  window.__snapDraft=__snapDraft;
  let draftT=null;
  function draftTick(){
    if(draftT) clearTimeout(draftT);
    draftT=setTimeout(function(){ const d=__snapDraft(); if(d) send('draft',d); },600);
  }

  // Insert text at the cursor (used by the app after importing an attachment).
  function __insertSnippet(text){
    const ta=document.getElementById('ta'); if(!ta) return;
    const s=ta.selectionStart||0;
    ta.setRangeText(text, s, ta.selectionEnd||s, 'end');
    ta.focus(); updateWC(); draftTick();
  }
  window.__insertSnippet=__insertSnippet;

  function updateWC(){
    const ta=document.getElementById('ta'), el=document.getElementById('wc');
    if(!ta||!el) return;
    const t=ta.value, words=(t.match(/\S+/g)||[]).length;
    el.textContent=words+' words · '+t.length+' chars';
  }

  // ---------- full-page PDF export helpers ----------
  function __preparePDF(){
    document.documentElement.classList.add('pdfmode');
    return document.documentElement.scrollHeight;
  }
  function __endPDF(){ document.documentElement.classList.remove('pdfmode'); }
  window.__preparePDF=__preparePDF; window.__endPDF=__endPDF;

  // ---------- pin / unpin (stored as frontmatter, so it survives in the .md file) ----------
  function setFM(body,key,val){
    let s=body||'';
    const m=s.match(/^---\s*\n([\s\S]*?)\n---\s*\n?/);
    if(m){
      let block=m[1].split('\n').filter(function(l){ return l.split(':')[0].trim().toLowerCase()!==key; });
      if(val!==null) block.push(key+': '+val);
      return '---\n'+block.join('\n')+'\n---\n'+s.slice(m[0].length);
    }
    return val===null ? s : '---\n'+key+': '+val+'\n---\n'+s;
  }
  function togglePin(){
    const n=cur(); if(!n.name) return;
    n.pinned=!n.pinned;
    n.body=setFM(n.body,'pinned',n.pinned?'true':null);
    send('save',{name:n.name, body:n.body});
    showToast(n.pinned?'📌':'📄', n.pinned?'Pinned':'Unpinned', n.title);
    route();
  }

  // ---------- markdown formatting toolbar (for people who don't write Markdown) ----------
  function taEl(){ return document.getElementById('ta'); }
  function surround(before, after){
    const ta=taEl(); if(!ta) return; const s=ta.selectionStart, e=ta.selectionEnd;
    const sel=ta.value.slice(s,e);
    ta.setRangeText(before+sel+after, s, e, 'end');
    if(sel){ ta.selectionStart=s+before.length; ta.selectionEnd=s+before.length+sel.length; }
    else { ta.selectionStart=ta.selectionEnd=s+before.length; }
    ta.focus();
  }
  function linePrefix(prefix){
    const ta=taEl(); if(!ta) return; const s=ta.selectionStart, e=ta.selectionEnd; const v=ta.value;
    const ls=v.lastIndexOf('\n',s-1)+1; let le=v.indexOf('\n',e); if(le<0) le=v.length;
    const block=v.slice(ls,le).split('\n').map(function(l){ return prefix+l; }).join('\n');
    ta.setRangeText(block, ls, le, 'end'); ta.focus();
  }
  function mdLink(){
    const ta=taEl(); if(!ta) return; const s=ta.selectionStart, e=ta.selectionEnd;
    const sel=ta.value.slice(s,e)||'text';
    ta.setRangeText('['+sel+'](url)', s, e, 'end');
    const us=s+sel.length+3; ta.selectionStart=us; ta.selectionEnd=us+3; ta.focus();   // select "url" placeholder
  }
  function mdToolbar(){
    return '<div class="mdbar">'
     +'<button title="Heading" onclick="linePrefix(\'## \')">H</button>'
     +'<button title="Bold (⌘B)" onclick="surround(\'**\',\'**\')"><b>B</b></button>'
     +'<button title="Italic (⌘I)" onclick="surround(\'*\',\'*\')"><i>I</i></button>'
     +'<span class="sep"></span>'
     +'<button title="Bulleted list" onclick="linePrefix(\'- \')">&#8226;</button>'
     +'<button title="Quote" onclick="linePrefix(\'> \')">&#10077;</button>'
     +'<button title="Inline code" onclick="surround(\'`\',\'`\')">&lt;/&gt;</button>'
     +'<span class="sep"></span>'
     +'<button title="Link" onclick="mdLink()">&#128279;</button>'
     +'<button title="Link to another note — [[Note]]" onclick="wikiInsert()">[[&nbsp;]]</button>'
     +'<button title="Attach image / PDF / file" onclick="send(\'attach\')">&#128206;</button>'
     +'</div>';
  }
  function wikiInsert(){
    const ta=taEl(); if(!ta) return; const s=ta.selectionStart, e=ta.selectionEnd;
    const sel=ta.value.slice(s,e);
    if(sel){ surround('[[',']]'); return; }
    const names=NOTES.slice(0,40).map(function(n){return n.title;}).join(', ');
    const ref=prompt('Link to which note?'+(names?'\n('+names.slice(0,200)+(names.length>200?'…':'')+')':''),'');
    if(!ref) return;
    ta.setRangeText('[['+ref+']]', s, e, 'end'); ta.focus(); draftTick();
  }
  function delNote(){ const n=cur(); if(!confirm('Delete “'+n.title+'”? This removes the note and its Spotlight app.')) return;
    send('delete',{name:n.name});
    if(active>=0){ NOTES.splice(active,1); active=0; draft=null; view='home'; }
    else { curRun=null; active=0; draft=null; view='runs'; runsCache=null; }
    route(); }

  // ---------- clipboard ----------
  function showClips(){ view='clips'; route(); }
  const KINDS=[['fav','★'],['all','All'],['link','Links'],['email','Emails'],['code','Code'],['error','Errors'],
    ['path','Paths'],['color','Colors'],['ip','IPs'],['phone','Phones'],['image','Images'],['video','Videos'],['pdf','PDFs'],['file','Files'],['text','Text']];
  function twoDigit(n){ return (n<10?'0':'')+n; }
  function agoStr(ts){
    const s=Math.max(0,Date.now()/1000-ts);
    if(s<60) return 'now'; if(s<3600) return Math.floor(s/60)+'m';
    if(s<86400) return Math.floor(s/3600)+'h'; if(s<86400*30) return Math.floor(s/86400)+'d';
    const d=new Date(ts*1000); return d.toLocaleDateString(undefined,{month:'short',day:'numeric'});
  }
  function timeStr(ts){ const d=new Date(ts*1000); return twoDigit(d.getHours())+':'+twoDigit(d.getMinutes()); }
  function dayKey(ts){ const d=new Date(ts*1000); const n=new Date();
    const dd=new Date(d.getFullYear(),d.getMonth(),d.getDate()); const t0=new Date(n.getFullYear(),n.getMonth(),n.getDate());
    const diff=Math.round((t0-dd)/86400000);
    if(diff===0) return 'Today'; if(diff===1) return 'Yesterday'; if(diff>1&&diff<7) return d.toLocaleDateString(undefined,{weekday:'long'});
    return d.toLocaleDateString(undefined,{year:'numeric',month:'short',day:'numeric'}); }
  function icon(kind){ return kind==='video'?'🎞':kind==='pdf'?'📕':kind==='file'?'📄':kind==='image'?'🖼':'📋'; }
  function hasFileActions(c){ return c.path && (c.kind==='image'||c.kind==='video'||c.kind==='file'||c.kind==='pdf'); }
  function clipActs(c){
    if(!hasFileActions(c)) return '';
    return '<div class="cacts">'
      +'<button onclick="actClip(event,\''+c.id+'\',\'clip-copy-path\',\'Path copied\')">Copy Path</button>'
      +'<button onclick="actClip(event,\''+c.id+'\',\'clip-copy-file\',\'File copied — paste it anywhere\')">Copy File</button>'
      +'<button onclick="actClip(event,\''+c.id+'\',\'clip-open\',\'Opening…\')">Open</button>'
      +'<button onclick="actClip(event,\''+c.id+'\',\'clip-reveal\',\'Showing in Finder\')">Reveal</button></div>';
  }
  function actClip(ev,id,action,msg){
    ev.stopPropagation();
    const c=CLIPS.find(x=>x.id===id); if(!c) return;
    send(action,{id:id});
    showToast(clipInner(c)||icon(c.kind), msg, shortLabel(c));
  }
  function badgeText(c){ return c.kind==='code' ? ('Code'+(c.lang?' · '+c.lang:'')) : c.kind; }
  function clipInner(c){
    if(c.kind==='image'){ return (c.thumb?'<img class="thumb" src="'+c.thumb+'">':'<div class="ficon">🖼</div>'); }
    if(c.kind==='video'||c.kind==='file'||c.kind==='pdf'){ return '<div class="ficon">'+icon(c.kind)+'</div>'; }
    if(c.kind==='color'){ return '<div class="swatch" style="background:'+escHtml(c.preview||'#000')+'"></div>'; }
    return '';
  }
  function clipMain(c){
    let cls='prev', txt=escHtml(c.preview||'');
    if(c.kind==='code'||c.kind==='path'||c.kind==='error') cls='prev mono';
    else if(c.kind==='link'||c.kind==='email') cls='prev linkish';
    let meta='';
    if(c.kind==='image'||c.kind==='video'||c.kind==='file'||c.kind==='pdf'){ txt=escHtml(c.name||'file'); meta=escHtml(c.path||''); }
    else if(c.len&&c.len>1400){ meta=(c.len)+' chars'; }
    const cnt=(c.count&&c.count>1)?'<span class="cnt">×'+c.count+'</span>':'';
    return '<span class="badge '+c.kind+'">'+escHtml(badgeText(c))+'</span>'+cnt
      +'<div class="'+cls+'">'+txt+'</div>'+(meta?'<div class="cmeta">'+meta+'</div>':'');
  }
  function shortLabel(c){
    if(c.kind==='image'||c.kind==='video'||c.kind==='file'||c.kind==='pdf') return c.name||'file';
    let s=(c.preview||'').replace(/\s+/g,' ').trim();
    return s.length>60 ? s.slice(0,60)+'…' : s;
  }
  function copyClip(id){
    const c=CLIPS.find(x=>x.id===id); if(!c) return;
    send('clip-copy',{id:id});
    showToast(clipInner(c), 'Now copied · '+badgeText(c), shortLabel(c));
  }
  let toastT=null;
  function showToast(iconHtml, title, sub){
    let t=document.getElementById('toast');
    t.innerHTML='<div class="ticon">'+(iconHtml||'📋')+'</div><div class="tbody"><div class="tt">'
      +escHtml(title)+'</div><div class="ts">'+escHtml(sub||'')+'</div></div>';
    t.classList.add('show');
    if(toastT) clearTimeout(toastT);
    toastT=setTimeout(function(){ t.classList.remove('show'); }, 1900);
  }
  function toggleFav(id,ev){ ev.stopPropagation(); const c=CLIPS.find(x=>x.id===id); if(!c) return;
    c.fav=!c.fav; send('clip-fav',{id:id,fav:!!c.fav}); renderClipList(); }
  function delClip(id,ev){ ev.stopPropagation(); send('clip-delete',{id:id}); CLIPS=CLIPS.filter(c=>c.id!==id); renderClipList(); }
  function clearClips(){ if(!confirm('Clear all clipboard history?')) return; send('clip-clear'); CLIPS=[]; route(); }
  function clipMatches(c){
    const q=clipSearch.trim().toLowerCase(); if(!q) return true;
    return ((c.preview||'')+' '+(c.name||'')+' '+(c.path||'')+' '+(c.lang||'')+' '+c.kind).toLowerCase().indexOf(q)>=0;
  }
  function renderClipList(){
    const cont=document.getElementById('cliplist'); if(!cont) return;
    const list=CLIPS.filter(c=>(clipFilter==='all'||(clipFilter==='fav'?c.fav:c.kind===clipFilter))&&clipMatches(c));
    if(!list.length){ cont.innerHTML='<div class="empty">'+(!clipsLoaded?'…':clipSearch?'No matches.':'Nothing here yet.<br>Copy something and it shows up.')+'</div>'; return; }
    let html='', lastDay='';
    list.forEach(function(c){
      const dk=dayKey(c.ts);
      if(dk!==lastDay){ html+='<div class="daterow">'+escHtml(dk)+'</div>'; lastDay=dk; }
      html+='<div class="clip" onclick="copyClip(\''+c.id+'\')">'
        +clipInner(c)+'<div class="cbody">'+clipMain(c)+clipActs(c)+'<div class="cmeta">'+timeStr(c.ts)+'</div></div>'
        +'<span class="star'+(c.fav?' on':'')+'" onclick="toggleFav(\''+c.id+'\',event)">'+(c.fav?'★':'☆')+'</span>'
        +'<span class="x" onclick="delClip(\''+c.id+'\',event)">×</span></div>';
    });
    cont.innerHTML=html;
  }

  // ---------- screen captures ----------
  function showScreens(){ view='screens'; route(); }
  function screenIcon(c){ return (c&&c.kind==='video')?'🎬':'🖼'; }
  function curScreenItem(){ return SCREENS.find(function(s){return s.id===curScreen;}) || null; }
  function openScreen(id){ curScreen=id; view='screen'; route(); }
  function screenMatches(c){
    const q=screenSearch.trim().toLowerCase(); if(!q) return true;
    return ((c.name||'')+' '+(c.note||'')+' '+c.kind).toLowerCase().indexOf(q)>=0;
  }
  function screenInner(c){
    if(c.thumb){ return '<div class="shotthumb"><img class="thumb" src="'+c.thumb+'">'+(c.kind==='video'?'<span class="playbadge">▶</span>':'')+'</div>'; }
    return '<div class="ficon">'+screenIcon(c)+'</div>';
  }
  function delScreen(id,ev){ ev.stopPropagation();
    if(!confirm('Remove this capture from LogicPacks? The file itself stays on disk.')) return;
    send('screen-delete',{id:id}); SCREENS=SCREENS.filter(function(s){return s.id!==id;}); renderScreenList(); }
  function screenAct(ev,id,action,msg){ ev.stopPropagation(); send(action,{id:id});
    const c=SCREENS.find(function(s){return s.id===id;});
    showToast(c&&c.thumb?'<img class="thumb" src="'+c.thumb+'">':screenIcon(c), msg, (c&&c.name)||''); }
  function renderScreenList(){
    const cont=document.getElementById('screenlist'); if(!cont) return;
    const list=SCREENS.filter(function(c){ return (screenFilter==='all'||c.kind===screenFilter) && screenMatches(c); });
    if(!list.length){ cont.innerHTML='<div class="empty">'+(!screensLoaded?'…':screenSearch?'No matches.':'Nothing here yet.<br>Take a screenshot (⌘⇧4) or record your screen (⌘⇧5) and it lands here.')+'</div>'; return; }
    let html='', lastDay='';
    list.forEach(function(c){
      const dk=dayKey(c.ts);
      if(dk!==lastDay){ html+='<div class="daterow">'+escHtml(dk)+'</div>'; lastDay=dk; }
      const noteLine=c.note?'<div class="cmeta snote">📝 '+escHtml(c.note)+'</div>':'';
      html+='<div class="clip" onclick="openScreen(\''+c.id+'\')">'
        +screenInner(c)+'<div class="cbody">'
        +'<span class="badge '+c.kind+'">'+(c.kind==='video'?'Recording':'Screenshot')+'</span>'
        +'<div class="prev">'+escHtml(c.name||'')+'</div>'+noteLine
        +'<div class="cacts">'
          +'<button onclick="screenAct(event,\''+c.id+'\',\'screen-open\',\'Opening…\')">Open</button>'
          +'<button onclick="screenAct(event,\''+c.id+'\',\'screen-reveal\',\'Showing in Finder\')">Reveal</button>'
          +'<button onclick="screenAct(event,\''+c.id+'\',\'screen-copy-file\',\'File copied — paste anywhere\')">Copy</button>'
        +'</div><div class="cmeta">'+timeStr(c.ts)+'</div></div>'
        +'<span class="x" onclick="delScreen(\''+c.id+'\',event)">×</span></div>';
    });
    cont.innerHTML=html;
  }
  function saveScreenNote(){
    const c=curScreenItem(); if(!c){ showScreens(); return; }
    const ta=document.getElementById('snote'); const val=ta?ta.value:'';
    c.note=val; send('screen-note',{id:c.id,note:val});
    showToast('📝','Note saved',c.name||''); showScreens();
  }


  // ---------- home (2.0.1): ledger switcher, search, top categories + More, recent list ----------
  const ICONS={
    clip:'<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.3"><rect x="3.5" y="2.5" width="9" height="11.5" rx="1.8"/><path d="M6 2.5h4v1.6H6z" fill="currentColor" stroke="none"/><path d="M5.8 7.2h4.4M5.8 9.6h3"/></svg>',
    screen:'<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.3"><rect x="2" y="3" width="12" height="8.5" rx="1.6"/><path d="M6 14h4M8 11.5V14"/></svg>',
    expand:'<svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.3"><path d="M9.5 2.5h4v4M6.5 13.5h-4v-4M13.5 2.5 9 7M2.5 13.5 7 9"/></svg>',
    dots:'<svg width="16" height="16" viewBox="0 0 16 16" fill="currentColor"><circle cx="3.5" cy="8" r="1.2"/><circle cx="8" cy="8" r="1.2"/><circle cx="12.5" cy="8" r="1.2"/></svg>',
    search:'<svg width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5"><circle cx="7" cy="7" r="4.5"/><path d="m10.5 10.5 3 3"/></svg>',
    chev:'<svg width="10" height="10" viewBox="0 0 10 10" fill="none" stroke="currentColor" stroke-width="1.4"><path d="m2.5 4 2.5 2.5L7.5 4"/></svg>',
    inbox:'<svg width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.3"><path d="M2.5 9.5 4 3.5h8l1.5 6v3h-11z"/><path d="M2.5 9.5h3.2l.8 1.5h3l.8-1.5h3.2"/></svg>',
    runs:'<svg width="14" height="14" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.3"><path d="M4 3v10M4 3h7l-1.5 2.5L11 8H4"/></svg>',
    pin:'<svg width="10" height="10" viewBox="0 0 10 10" fill="currentColor"><path d="M3 1h4l-.6 3 1.6 1.6H5.5V9L5 9.6 4.5 9V5.6H2L3.6 4z"/></svg>',
    plus:'<svg width="12" height="12" viewBox="0 0 12 12" fill="none" stroke="currentColor" stroke-width="1.6"><path d="M6 1.5v9M1.5 6h9"/></svg>'
  };
  // Ledgers: the app fills this in once ledgers exist; until then the switcher holds just the local notes.
  let LEDGERS=[{id:'main', name:'My notes', owner:'', current:true}];
  let INBOX=0, selIdx=-1;
  function __setLedgers(l){ if(l&&l.length) LEDGERS=l; if(view==='home') route(); }
  function __setInbox(n){ INBOX=n||0; if(view==='home'){ const b=document.getElementById('inboxbd'); if(b){ b.textContent=INBOX; b.style.display=INBOX?'flex':'none'; } } }
  window.__setLedgers=__setLedgers; window.__setInbox=__setInbox;

  // "How-to" and "How-To" are one category: group by a folded key, show the most used spelling.
  function catKey(c){ return (c||'General').toLowerCase().replace(/[\s_-]+/g,'-').replace(/&/g,'and'); }
  function catModel(){
    const by={};
    NOTES.forEach(function(n){ const raw=n.category||'General', k=catKey(raw);
      const e=by[k]||(by[k]={key:k, count:0, last:0, names:{}});
      e.count++; e.names[raw]=(e.names[raw]||0)+1; if((n.mtime||0)>e.last) e.last=n.mtime||0; });
    const all=Object.keys(by).map(function(k){ const e=by[k];
      e.label=Object.keys(e.names).sort(function(x,y){ return e.names[y]-e.names[x]; })[0]; return e; });
    const recent=all.slice().sort(function(a,b){ return b.last-a.last; });
    return {all:all.sort(function(a,b){ return a.label.localeCompare(b.label); }), recent:recent, by:by};
  }
  function curLedger(){ return LEDGERS.find(function(l){return l.current;})||LEDGERS[0]; }
  function renderHome(){
    const L=curLedger();
    bar().innerHTML='<button class="lsw" id="lsw" onclick="ledgerMenu(this)" title="Switch ledger">'
        +'<span class="av">'+escHtml((L.name||'M').charAt(0).toUpperCase())+'</span>'
        +'<span class="nm">'+escHtml(L.name)+(L.owner?' <span class="sub">'+escHtml(L.owner)+'</span>':'')+'</span>'+ICONS.chev+'</button>'
      +'<span class="spring"></span>'
      +'<button class="ib" title="Clipboard history" aria-label="Clipboard history" onclick="showClips()">'+ICONS.clip+'</button>'
      +'<button class="ib" title="Screen captures" aria-label="Screen captures" onclick="showScreens()">'+ICONS.screen+'</button>'
      +'<button class="ib" title="Open the LogicPacks window" aria-label="Open the LogicPacks window" onclick="send(\'open-app\')">'+ICONS.expand+'</button>'
      +'<button class="ib" title="More" aria-label="More" onclick="moreMenu(this)">'+ICONS.dots+'</button>';
    const cm=catModel(); window.__cm=cm;
    if(noteFilter!=='All' && !cm.by[noteFilter]) noteFilter='All';
    let top=cm.recent.slice(0,6);
    if(noteFilter!=='All' && !top.some(function(e){return e.key===noteFilter;})) top=top.slice(0,5).concat([cm.by[noteFilter]]);
    const tab=function(key,label,count,col){ const on=noteFilter===key;
      return '<button class="tab'+(on?' on':'')+'" data-k="'+escHtml(key)+'" onclick="setCat(this.dataset.k)">'
        +(col?'<span class="d" style="background:'+col+'"></span>':'')+escHtml(label)+'<span class="n">'+count+'</span></button>'; };
    const tabs=tab('All','All',NOTES.length,'')+top.map(function(e){ return tab(e.key,e.label,e.count,catColor(e.label)); }).join('');
    const moreBtn=cm.all.length>top.length?'<button class="tab more" onclick="catMenu(this)" title="All '+cm.all.length+' categories">More '+ICONS.chev+'</button>':'';
    appEl().className='';
    appEl().innerHTML='<div class="hhead"><div class="qbox">'+ICONS.search+'<input id="noteq" type="search" placeholder="Search '+escHtml(L.name)+'" '
        +'oninput="noteSearchInput(this.value)" value="'+escHtml(noteSearch)+'" autocomplete="off" spellcheck="false"></div>'
      +'<div class="tabrow"><div class="tabs" id="tabs">'+tabs+'</div>'+moreBtn+'</div></div>'
      +'<div class="nl" id="notelist"></div>';
    renderNoteList();
    const q=document.getElementById('noteq');
    if(q){ q.focus(); q.setSelectionRange(q.value.length,q.value.length);
      q.addEventListener('keydown',listKeys); }
    const on=document.querySelector('.tab.on'); if(on) on.scrollIntoView({inline:'nearest',block:'nearest'});
    foot().innerHTML='<button class="fbtn" onclick="send(\'open-section\',{section:\'inbox\'})" title="New comments, issues, fixes and invites for you">'+ICONS.inbox+'Inbox'
        +'<span class="bd" id="inboxbd" style="display:'+(INBOX?'flex':'none')+'">'+INBOX+'</span></button>'
      +'<button class="fbtn" onclick="showRuns()" title="Automation run logs, kept apart from notes">'+ICONS.runs+'Runs</button>'
      +'<span class="spring"></span>'
      +'<button class="fbtn pri" onclick="addNote()" title="New note (⌘N)">'+ICONS.plus+'New note</button>';
  }
  function setCat(k){ noteFilter=k; selIdx=-1; closeMenu(); route(); }
  function closeMenu(){ const m=document.getElementById('menu'); if(m) m.remove(); document.querySelectorAll('.lsw.open').forEach(function(e){e.classList.remove('open');}); }
  function openMenu(anchor, html, alignRight){
    closeMenu(); const r=anchor.getBoundingClientRect(); const m=document.createElement('div');
    m.className='menu'; m.id='menu'; m.innerHTML=html; document.body.appendChild(m);
    const w=m.offsetWidth; m.style.top=(r.bottom+4)+'px';
    m.style.left=Math.max(8,Math.min(window.innerWidth-w-8, alignRight?r.right-w:r.left))+'px';
    setTimeout(function(){ document.addEventListener('mousedown',outside,true); },0);
    function outside(ev){ if(!m.contains(ev.target)){ document.removeEventListener('mousedown',outside,true); closeMenu(); } }
  }
  function ledgerMenu(el){
    el.classList.add('open');
    const mine=LEDGERS.filter(function(l){return !l.shared && !l.core;}), shared=LEDGERS.filter(function(l){return l.shared;}), core=LEDGERS.filter(function(l){return l.core;});
    const item=function(l){ return '<div class="mi" data-id="'+escHtml(l.id)+'" onclick="pickLedger(this.dataset.id)"'+(l.current?'':' title="Opens in the LogicPacks window"')+'><span class="ck">'+(l.current?'✓':'')+'</span>'
      +escHtml(l.name)+(l.owner?'<span style="opacity:.5;margin-left:6px;font-size:11px">'+escHtml(l.owner)+'</span>':'')
      +(l.count!==undefined?'<span class="n">'+l.count+'</span>':'')+'</div>'; };
    let h=mine.map(item).join('');
    h+='<div class="ms"></div><div class="mh">Shared with you</div>'+(shared.length?shared.map(item).join(''):'<div class="mi dis"><span class="ck"></span>None yet</div>');
    if(core.length) h+='<div class="ms"></div>'+core.map(item).join('');
    openMenu(el,h,false);
  }
  function pickLedger(id){ closeMenu(); const l=LEDGERS.find(function(x){return x.id===id;}); if(!l||l.current) return; send('ledger',{id:id}); }
  function catMenu(el){
    const cm=window.__cm; const h='<div class="mi" onclick="setCat(\'All\')"><span class="ck">'+(noteFilter==='All'?'✓':'')+'</span>All notes<span class="n">'+NOTES.length+'</span></div><div class="ms"></div>'
      +cm.all.map(function(e){ return '<div class="mi" data-k="'+escHtml(e.key)+'" onclick="setCat(this.dataset.k)"><span class="ck">'+(noteFilter===e.key?'✓':'')+'</span>'
        +'<span class="d" style="width:6px;height:6px;border-radius:50%;background:'+catColor(e.label)+'"></span>'+escHtml(e.label)+'<span class="n">'+e.count+'</span></div>'; }).join('');
    openMenu(el,h,true);
  }
  function moreMenu(el){
    openMenu(el,'<div class="mi" onclick="closeMenu();send(\'reveal\')">Show notes folder</div>'
      +'<div class="mi" onclick="closeMenu();showRuns()">Run logs</div>'
      +'<div class="ms"></div><div class="mi" onclick="send(\'quit\')">Quit LogicPacks</div>',true);
  }
  function visibleRows(){ return Array.prototype.slice.call(document.querySelectorAll('#notelist .nr')); }
  function markSel(){ visibleRows().forEach(function(r,i){ r.classList.toggle('sel',i===selIdx); if(i===selIdx) r.scrollIntoView({block:'nearest'}); }); }
  function listKeys(ev){
    const rows=visibleRows(); if(!rows.length) return;
    if(ev.key==='ArrowDown'){ ev.preventDefault(); selIdx=Math.min(rows.length-1,selIdx+1); markSel(); }
    else if(ev.key==='ArrowUp'){ ev.preventDefault(); selIdx=Math.max(0,selIdx-1); markSel(); }
    else if(ev.key==='Enter'){ ev.preventDefault(); rows[Math.max(0,selIdx)].click(); }
  }

  // ---------- notes home list (category + text search) ----------
  // Stable per-category color: fixed hues for the known categories, hashed palette for new ones.
  const CAT_COLORS={'AI & LLM':'#a855f7','Social & Posting':'#0a72ff','Infra & Data':'#0ea5a5',
    'Servers & SSH':'#e0873a','Reference':'#7c7cff','General':'#7d8797'};
  const CAT_PALETTE=['#a855f7','#0a72ff','#0ea5a5','#e0873a','#e0384e','#22a06b','#7c7cff','#d4a017'];
  function catColor(c){
    if(!c) c='General';
    if(CAT_COLORS[c]) return CAT_COLORS[c];
    let h=0; for(let i=0;i<c.length;i++){ h=(h*31+c.charCodeAt(i))>>>0; }
    return CAT_PALETTE[h%CAT_PALETTE.length];
  }
  // Search: title / category / tags / preview match instantly here; the app answers full-text
  // matches through __searchResult() (debounced) and the list re-renders when they land.
  let searchNames=null, searchT=null, searchFor='';
  function noteMatches(n){
    const q=noteSearch.trim().toLowerCase(); if(!q) return true;
    const hay=((n.title||'')+' '+(n.category||'')+' '+((n.tags||[]).join(' '))+' '+(n.preview||'')).toLowerCase();
    if(hay.indexOf(q)>=0) return true;
    return !!(searchNames && searchFor===q && searchNames[n.name]);
  }
  function noteSearchInput(v){
    noteSearch=v; renderNoteList();
    if(searchT) clearTimeout(searchT);
    const q=v.trim(); if(!q){ searchNames=null; return; }
    searchT=setTimeout(function(){ send('search',{q:q}); },120);
  }
  function __searchResult(r){
    if((r.q||'').trim().toLowerCase()!==noteSearch.trim().toLowerCase()) return;
    searchFor=(r.q||'').trim().toLowerCase(); searchNames={}; (r.names||[]).forEach(function(n){ searchNames[n]=1; });
    if(view==='home') renderNoteList();
  }
  window.__searchResult=__searchResult;
  function renderNoteList(){
    const cont=document.getElementById('notelist'); if(!cont) return;
    selIdx=-1;
    const list=NOTES.map(function(n,idx){ return {n:n,idx:idx}; })
      .filter(function(o){ return noteFilter==='All' || catKey(o.n.category)===noteFilter; })
      .filter(function(o){ return noteMatches(o.n); });
    // Pinned first, then most recently changed.
    list.sort(function(a,b){ return ((b.n.pinned?1:0)-(a.n.pinned?1:0)) || ((b.n.mtime||0)-(a.n.mtime||0)); });
    const rows=list.slice(0,200).map(function(o){ const n=o.n; const col=catColor(n.category||'General');
        const sn=(n.preview!==undefined?n.preview:firstText(n.body))||'';
        return '<div class="nr" onclick="openNote('+o.idx+')" title="'+escHtml(n.category||'General')+'">'
          +'<span class="d" style="background:'+col+'"></span>'
          +'<div class="t">'+escHtml(n.title)+'</div>'
          +'<div class="w"'+(n.pinned?' title="Pinned"':'')+'>'+(n.pinned?ICONS.pin:'')+(n.mtime?agoStr(n.mtime):'')+'</div>'
          +'<div class="s">'+escHtml(sn)+'</div></div>';
      }).join('');
    const more=list.length>200?'<div class="nh">'+(list.length-200)+' more. Search to narrow down.</div>':'';
    cont.innerHTML = rows ? rows+more : '<div class="empty">'+(noteSearch?'No notes match “'+escHtml(noteSearch)+'”.':(NOTES.length?'Nothing in this category yet.':'No notes yet. Press New note to write the first one.'))+'</div>';
  }

  function __clips(list){ CLIPS=list||[]; clipsLoaded=true; if(view==='clips') route(); }
  function __screens(list){ SCREENS=list||[]; screensLoaded=true; if(view==='screens'||view==='screen') route(); }
  window.__clips=__clips; window.__screens=__screens;

  // ---------- run logs (paged in from the app, 40 at a time) ----------
  const RUN_PAGE=40;
  let runsCache=null, runAgent='', runSearch='', runsT=null, runsLoading=false;
  function showRuns(){ view='runs'; route(); }
  function fetchRuns(offset){
    runsLoading=true;
    send('runs',{agent:runAgent, q:runSearch.trim(), offset:offset||0, limit:RUN_PAGE});
  }
  function __runsPage(r){
    runsLoading=false;
    if(r.agent!==runAgent || (r.q||'')!==runSearch.trim()) return;   // stale answer
    if(r.offset>0 && runsCache && runsCache.agent===r.agent && runsCache.q===r.q){ runsCache.items=runsCache.items.concat(r.items||[]); runsCache.total=r.total; runsCache.groups=r.groups; }
    else runsCache={agent:r.agent, q:r.q, items:r.items||[], total:r.total, all:r.all, groups:r.groups||[]};
    if(view==='runs') route();
  }
  window.__runsPage=__runsPage;
  function runSearchInput(v){
    runSearch=v; if(runsT) clearTimeout(runsT);
    runsT=setTimeout(function(){ runsCache=null; fetchRuns(0); route(); },150);
  }
  function setRunAgent(a){ runAgent=a; runsCache=null; fetchRuns(0); route(); }
  function moreRuns(){ if(runsCache && !runsLoading) fetchRuns(runsCache.items.length); }
  function openRun(name){
    const it=runsCache && runsCache.items.find(function(x){return x.name===name;});
    curRun=it||{name:name,title:name,run:true}; active=-1; noteBack='runs'; view='note'; route();
  }
  function shortAgent(a){ return a.replace(/[-_]+/g,' ').replace(/\b\w/g,function(c){return c.toUpperCase();}); }
  function renderRunsView(){
    const c=runsCache;
    const need=!c || c.agent!==runAgent || c.q!==runSearch.trim();
    if(need && !runsLoading) fetchRuns(0);
    const groups=(c&&c.groups)||[];
    const chips='<div class="chip'+(runAgent===''?' active':'')+'" onclick="setRunAgent(\'\')">All'+(c?' <span class="cc">'+c.all+'</span>':'')+'</div>'
      +groups.map(function(g){ return '<div class="chip'+(runAgent===g.agent?' active':'')+'" data-a="'+escHtml(g.agent)+'" onclick="setRunAgent(this.dataset.a)">'
        +escHtml(shortAgent(g.agent))+' <span class="cc">'+g.count+'</span></div>'; }).join('');
    let rows='';
    if(!c || need) rows='<div class="empty loading">…</div>';
    else if(!c.items.length) rows='<div class="empty">'+(runSearch?'No runs match.':'No run logs yet.')+'</div>';
    else {
      rows=c.items.map(function(n){ return '<div class="row run" data-n="'+escHtml(n.name)+'" onclick="openRun(this.dataset.n)"><div class="ic">⚙️</div>'
        +'<div class="tx"><div class="tt">'+escHtml(n.title)+'</div><div class="pv">'+escHtml(n.preview||'')+'</div></div>'
        +(n.mtime?'<div class="when">'+agoStr(n.mtime)+'</div>':'')+'<div class="chev">›</div></div>'; }).join('');
      if(c.items.length<c.total) rows+='<div class="more" onclick="moreRuns()">'+(runsLoading?'Loading…':'Show more · '+(c.total-c.items.length)+' left')+'</div>';
    }
    appEl().className='';
    appEl().innerHTML='<div class="chips ntop">'+chips+'</div>'
      +'<input class="search" id="runq" type="search" placeholder="Search run logs…" oninput="runSearchInput(this.value)" value="'+escHtml(runSearch)+'">'
      +'<div class="list" id="runlist">'+rows+'</div>';
    const q=document.getElementById('runq'); if(runSearch&&q){ q.focus(); q.setSelectionRange(q.value.length,q.value.length); }
  }

  function route(){
    if(view!=='home'){ const w=document.querySelector('.wrap'); if(w) w.classList.remove('home'); closeMenu(); }
    if(view==='runs'){
      bar().innerHTML='<button class="nav l" onclick="goHome()">‹ Notes</button>'
        +'<div class="mid">⚙️ Run logs</div><span class="spring"></span>';
      renderRunsView();
      foot().innerHTML='<button class="btn mut" onclick="send(\'reveal\')">Folder</button>'
        +'<span class="spring"></span><button class="btn mut" onclick="send(\'quit\')">Quit</button>';
    }
    else if(view==='home'){
      document.querySelector('.wrap').classList.add('home');
      renderHome();
    }
    else if(view==='note'){
      const n=cur();
      if(n.run && n.body!==undefined && n.title===n.name) n.title=titleOf(n.body);
      bar().innerHTML='<button class="nav l" onclick="goBack()">‹ '+(noteBack==='runs'?'Runs':'Notes')+'</button>'
        +'<div class="mid">'+(n.pinned?'📌 ':'')+escHtml(n.title)+'</div><span class="spring"></span>'
        +'<button class="plus" title="Open this note in the full app" onclick="send(\'open-note\',{name:cur().name})" style="font-size:15px;margin-right:2px">⤢</button>'
        +'<button class="nav r strong" onclick="openEdit()">Edit</button>';
      appEl().className='pad';
      if(!ensureBody(n)){ appEl().innerHTML='<div class="empty loading">…</div>'; foot().innerHTML=''; return; }
      // backlinks — every other note whose body wiki-links [[here]] (computed by the app)
      const refs=n.backlinks||[];
      const bl=refs.length?'<div class="backlinks"><div class="bt">Linked from</div>'
        +refs.map(function(x){return '<a class="wl" data-n="'+escHtml(x.name)+'" onclick="openNamed(this.dataset.n)">'+escHtml(x.title)+'</a>';}).join('')+'</div>':'';
      appEl().innerHTML=md(stripFM(n.body))+bl; appEl().scrollTop=0;
      foot().innerHTML='<button class="btn" onclick="send(\'copy\',{text:stripFM(cur().body)});showToast(\'📋\',\'Copied\',cur().title)">Copy</button>'
        +'<button class="btn" onclick="togglePin()">'+(n.pinned?'Unpin':'Pin')+'</button>'
        +'<button class="btn" onclick="send(\'export-pdf\',{name:cur().title})">PDF</button>'
        +'<button class="btn" onclick="send(\'cherrytree\')">CherryTree</button>'
        +'<button class="btn mut" onclick="send(\'reveal\')">Folder</button>'
        +'<span class="spring"></span><button class="btn mut" onclick="send(\'quit\')">Quit</button>';
    }
    else if(view==='edit'){
      bar().innerHTML='<button class="nav l mut" onclick="cancelEdit()">Cancel</button>'
        +'<div class="mid">'+(draft.isNew?'New Note':'Editing')+'</div>'
        +'<button class="nav r strong" onclick="saveEdit()">Save</button>';
      appEl().className='';
      appEl().innerHTML='<div class="edit">'
        +(draft.isNew?'<input id="nm" class="nminput" placeholder="Note name — e.g. Deploy steps" value="'+escHtml(draft.name||'')+'">':'')
        +mdToolbar()
        +'<textarea id="ta" spellcheck="false"></textarea>'
        +'<div class="hint"><span id="wc"></span>&nbsp;·&nbsp;paste an image to embed it'
        +(draft.isNew?'':'<span class="del" onclick="delNote()">Delete note</span>')+'</div></div>';
      const ta=document.getElementById('ta'); ta.value=draft.body;
      ta.addEventListener('keydown',function(ev){
        if((ev.metaKey||ev.ctrlKey)&&!ev.shiftKey&&!ev.altKey){
          const k=(ev.key||'').toLowerCase();
          if(k==='b'){ ev.preventDefault(); surround('**','**'); }
          else if(k==='i'){ ev.preventDefault(); surround('*','*'); }
          else if(k==='s'){ ev.preventDefault(); saveEdit(); }
        }
      });
      // Pasting an image (or a copied file) embeds it as an attachment instead of doing nothing.
      ta.addEventListener('paste',function(ev){
        const cd=ev.clipboardData;
        if(!cd) return;
        const hasFiles=Array.prototype.some.call(cd.types||[],function(t){return t==='Files';});
        const hasImg=Array.prototype.some.call(cd.items||[],function(it){return it.type&&it.type.indexOf('image/')===0;});
        const hasText=Array.prototype.some.call(cd.types||[],function(t){return t==='text/plain';});
        if((hasFiles||hasImg)&&!hasText){ ev.preventDefault(); send('paste-attach'); }
      });
      ta.addEventListener('input',function(){ updateWC(); draftTick(); });
      const nmEl=document.getElementById('nm');
      if(nmEl) nmEl.addEventListener('input',draftTick);
      updateWC();
      if(draft.isNew){ if(nmEl&&!nmEl.value) nmEl.focus(); else ta.focus(); }
      else ta.focus();
      foot().innerHTML='';
    }
    else if(view==='clips'){
      bar().innerHTML='<button class="nav l" onclick="goHome()">‹ Notes</button>'
        +'<div class="mid">Clipboard</div>'
        +'<button class="nav r mut" onclick="clearClips()">Clear</button>';
      appEl().className='';
      if(!clipsLoaded){ send('clips'); }
      const present={}; CLIPS.forEach(c=>present[c.kind]=1);
      const chips=KINDS.filter(k=>k[0]==='all'||k[0]==='fav'||present[k[0]]).map(function(k){
        return '<div class="chip'+(clipFilter===k[0]?' active':'')+'" onclick="clipFilter=\''+k[0]+'\';route()">'+escHtml(k[1])+'</div>'; }).join('');
      appEl().innerHTML='<div class="chips">'+chips+'</div>'
        +'<input class="search" id="clipq" type="search" placeholder="Search clipboard…" '
        +'oninput="clipSearch=this.value;renderClipList()" value="'+escHtml(clipSearch)+'">'
        +'<div id="cliplist"></div>';
      renderClipList();
      const q=document.getElementById('clipq'); if(clipSearch){ q.focus(); q.setSelectionRange(q.value.length,q.value.length); }
      appEl().scrollTop=0;
      foot().innerHTML='<button class="btn mut" onclick="goHome()">‹ Notes</button>'
        +'<span class="spring"></span><span class="btn mut" style="cursor:default">'+CLIPS.length+' items</span>'
        +'<button class="btn mut" onclick="send(\'quit\')">Quit</button>';
    }
    else if(view==='screens'){
      bar().innerHTML='<button class="nav l" onclick="goHome()">‹ Notes</button>'
        +'<div class="mid">Screen</div>'
        +'<button class="nav r mut" onclick="showClips()">Clipboard</button>';
      appEl().className='';
      if(!screensLoaded){ send('screens'); }
      const present={}; SCREENS.forEach(function(c){present[c.kind]=1;});
      const kinds=[['all','All'],['image','Screenshots'],['video','Recordings']];
      const chips=kinds.filter(function(k){return k[0]==='all'||present[k[0]];}).map(function(k){
        return '<div class="chip'+(screenFilter===k[0]?' active':'')+'" onclick="screenFilter=\''+k[0]+'\';route()">'+escHtml(k[1])+'</div>'; }).join('');
      appEl().innerHTML='<div class="chips">'+chips+'</div>'
        +'<input class="search" id="screenq" type="search" placeholder="Search captures — name, note…" '
        +'oninput="screenSearch=this.value;renderScreenList()" value="'+escHtml(screenSearch)+'">'
        +'<div id="screenlist"></div>';
      renderScreenList();
      const q=document.getElementById('screenq'); if(screenSearch){ q.focus(); q.setSelectionRange(q.value.length,q.value.length); }
      appEl().scrollTop=0;
      foot().innerHTML='<button class="btn mut" onclick="goHome()">‹ Notes</button>'
        +'<span class="spring"></span><span class="btn mut" style="cursor:default">'+SCREENS.length+' items</span>'
        +'<button class="btn mut" onclick="send(\'quit\')">Quit</button>';
    }
    else if(view==='screen'){
      const c=curScreenItem();
      if(!c){ showScreens(); return; }
      bar().innerHTML='<button class="nav l" onclick="showScreens()">‹ Screen</button>'
        +'<div class="mid">'+escHtml(c.name||'Capture')+'</div>'
        +'<button class="nav r strong" onclick="saveScreenNote()">Save</button>';
      appEl().className='pad';
      const media=(c.kind==='video')
        ? '<div class="imgblock shot vid" onclick="send(\'screen-open\',{id:curScreen})">'+(c.thumb?'<img src="'+c.thumb+'">':'')+'<span class="playbadge big">▶</span></div>'
        : '<div class="imgblock shot"><img src="cherry://screen/'+encodeURIComponent(c.id)+'"></div>';
      appEl().innerHTML=media
        +'<div class="snotebox"><div class="snotelbl">Note</div><textarea id="snote" spellcheck="false" placeholder="Write a note about this capture… (⌘S to save)">'+escHtml(c.note||'')+'</textarea></div>';
      appEl().scrollTop=0;
      const ta=document.getElementById('snote');
      if(ta){ ta.focus(); ta.setSelectionRange(ta.value.length,ta.value.length);
        ta.addEventListener('keydown',function(ev){ if((ev.metaKey||ev.ctrlKey)&&(ev.key||'').toLowerCase()==='s'){ ev.preventDefault(); saveScreenNote(); } }); }
      foot().innerHTML='<button class="btn" onclick="send(\'screen-open\',{id:curScreen});showToast(\'🖼\',\'Opening…\',(curScreenItem()||{}).name||\'\')">Open</button>'
        +'<button class="btn" onclick="send(\'screen-reveal\',{id:curScreen});showToast(\'📂\',\'Showing in Finder\',(curScreenItem()||{}).name||\'\')">Reveal in Finder</button>'
        +'<button class="btn" onclick="send(\'screen-copy-file\',{id:curScreen});showToast(\'📋\',\'File copied\',(curScreenItem()||{}).name||\'\')">Copy File</button>'
        +'<span class="spring"></span><button class="btn mut" onclick="send(\'quit\')">Quit</button>';
    }
  }
  // ---------- keyboard shortcuts ----------
  document.addEventListener('keydown',function(ev){
    const k=(ev.key||'').toLowerCase();
    if((ev.metaKey||ev.ctrlKey)&&!ev.shiftKey&&!ev.altKey){
      if(k==='n'&&view!=='edit'){ ev.preventDefault(); addNote(); }
      else if(k==='f'){
        if(view==='home'||view==='clips'||view==='screens'){ ev.preventDefault();
          const id=view==='home'?'noteq':(view==='clips'?'clipq':'screenq');
          const q=document.getElementById(id); if(q) q.focus(); }
      }
    } else if(k==='escape'){
      if(view==='note'){ ev.preventDefault(); goBack(); }
      else if(view==='runs'){ ev.preventDefault(); goHome(); }
      else if(view==='clips'){ ev.preventDefault(); goHome(); }
      else if(view==='screens'){ ev.preventDefault(); goHome(); }
      else if(view==='screen'){ ev.preventDefault(); showScreens(); }
      // in the editor Esc is left alone — drafts are preserved anyway
    }
  });
  route();
  send('ready');   // the app queues its first __show() until this arrives
</script></body></html>
"""#
