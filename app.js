const toggle = document.querySelector('.menu-toggle');
const navigation = document.querySelector('#navigation');
toggle.addEventListener('click', () => {
  const open = navigation.classList.toggle('open');
  toggle.setAttribute('aria-expanded', String(open));
});
navigation.addEventListener('click', event => {
  if (event.target.closest('a')) {
    navigation.classList.remove('open');
    toggle.setAttribute('aria-expanded', 'false');
  }
});

const stage = document.querySelector('.flight-stage');
stage.dataset.mode = 'duo';
document.querySelectorAll('[data-formation]').forEach(button => {
  button.addEventListener('click', () => {
    stage.dataset.mode = button.dataset.formation;
    document.querySelectorAll('[data-formation]').forEach(item =>
      item.setAttribute('aria-pressed', String(item === button)));
  });
});

const video = document.querySelector('video');
document.querySelectorAll('video').forEach(player => player.addEventListener('play', () => {
  document.querySelectorAll('video').forEach(other => {if (other !== player) other.pause();});
}));
const chapters = [...document.querySelectorAll('[data-time]')];
chapters.forEach(button => button.addEventListener('click', () => {
  video.currentTime = Number(button.dataset.time);
  video.scrollIntoView({behavior: 'smooth', block: 'center'});
  video.play().catch(() => video.focus());
}));
video.addEventListener('timeupdate', () => {
  const current = chapters.findLastIndex(button => video.currentTime >= Number(button.dataset.time));
  chapters.forEach((button, index) => button.classList.toggle('active', index === current));
});

const canvas = document.querySelector('#flight-canvas');
const ctx = canvas.getContext('2d');
const start = document.querySelector('#start-flight');
const reset = document.querySelector('#reset-flight');
const timer = document.querySelector('#flight-time');
const motion = matchMedia('(prefers-reduced-motion: reduce)');
const background = new Image();
const ship = new Image();
background.src = 'media/nebula.png';
ship.src = 'media/ship_p1.png';
const keys = new Set();
let running = false, started = false, visible = true, dragging = false, elapsed = 0, previewTime = 0, last = 0, flash = 0;
let pilot = {x: 500, y: 245};
const rocks = Array.from({length: 12}, (_, i) => ({
  x: 65 + (i * 173) % 870, y: (i * 71) % 330,
  r: 12 + (i * 7) % 19, angle: i * 1.7, speed: 22 + (i * 3) % 25
}));
function drawRock(rock) {
  ctx.save();
  ctx.translate(rock.x, rock.y);
  ctx.rotate(rock.angle);
  const gradient = ctx.createLinearGradient(-rock.r, -rock.r, rock.r, rock.r);
  gradient.addColorStop(0, '#dcaa9e');
  gradient.addColorStop(.45, '#82697b');
  gradient.addColorStop(1, '#382b43');
  ctx.fillStyle = gradient;
  ctx.strokeStyle = '#b9908c';
  ctx.lineWidth = 1;
  ctx.beginPath();
  for (let i = 0; i < 9; i++) {
    const a = i * Math.PI * 2 / 9;
    const r = rock.r * (.83 + .17 * Math.sin(i * 4.2 + rock.r));
    const x = Math.cos(a) * r, y = Math.sin(a) * r;
    if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
  }
  ctx.closePath(); ctx.fill(); ctx.stroke();
  ctx.fillStyle = '#49384d80';
  ctx.beginPath(); ctx.ellipse(-rock.r * .25, -rock.r * .2, rock.r * .24, rock.r * .16, .4, 0, Math.PI * 2); ctx.fill();
  ctx.restore();
}
function draw() {
  const w = canvas.width, h = canvas.height;
  ctx.fillStyle = '#130e21'; ctx.fillRect(0, 0, w, h);
  if (background.complete && background.naturalWidth) {
    ctx.globalAlpha = .58; ctx.drawImage(background, 0, 0, w, h); ctx.globalAlpha = 1;
  }
  ctx.strokeStyle = '#d8b6d018'; ctx.lineWidth = 1;
  for (let x = 0; x < w; x += 50) {ctx.beginPath();ctx.moveTo(x,0);ctx.lineTo(x,h);ctx.stroke();}
  for (let y = 0; y < h; y += 50) {ctx.beginPath();ctx.moveTo(0,y);ctx.lineTo(w,y);ctx.stroke();}
  rocks.forEach(drawRock);
  const x = started ? pilot.x : 500 + Math.sin(previewTime * .5) * 85;
  const y = started ? pilot.y : 245;
  const glow = ctx.createRadialGradient(x, y + 18, 1, x, y + 18, 34);
  glow.addColorStop(0, flash > 0 ? '#ff7853bb' : '#67dfff99'); glow.addColorStop(1, 'transparent');
  ctx.fillStyle = glow; ctx.fillRect(x - 36, y - 18, 72, 72);
  if (ship.complete && ship.naturalWidth) ctx.drawImage(ship, x - 23, y - 28, 46, 56);
}
function tick(now) {
  const dt = last ? Math.min((now - last) / 1000, .05) : 0;
  last = now;
  if (visible && (running || (!started && !motion.matches))) {
    previewTime += dt;
    rocks.forEach(rock => {
      rock.y += rock.speed * dt;
      rock.angle += dt * .15;
      if (rock.y > 350) {rock.y = -35; rock.x = 30 + Math.random() * 940;}
    });
    if (running) {
      elapsed += dt;
      const dx = Number(keys.has('ArrowRight') || keys.has('d')) - Number(keys.has('ArrowLeft') || keys.has('a'));
      const dy = Number(keys.has('ArrowDown') || keys.has('s')) - Number(keys.has('ArrowUp') || keys.has('w'));
      pilot.x = Math.max(24, Math.min(976, pilot.x + dx * 270 * dt));
      pilot.y = Math.max(30, Math.min(280, pilot.y + dy * 270 * dt));
      if (rocks.some(rock => Math.hypot(rock.x - pilot.x, rock.y - pilot.y) < rock.r + 13)) flash = .3;
      flash = Math.max(0, flash - dt);
      const seconds = Math.floor(elapsed);
      timer.textContent = String(Math.floor(seconds / 60)).padStart(2,'0') + ':' + String(seconds % 60).padStart(2,'0');
    }
    draw();
  }
  requestAnimationFrame(tick);
}
function setRunning(value) {
  running = value;
  canvas.style.touchAction = value ? 'none' : 'pan-y';
  if (value) {
    if (!started) {elapsed = 0; pilot = {x:500,y:245};}
    started = true; reset.hidden = false; canvas.focus({preventScroll:true});
  } else {keys.clear(); dragging = false;}
  setLabel(start, value ? 'Pause flight' : started ? 'Resume flight' : 'Start flight');
}
start.addEventListener('click', () => setRunning(!running));
reset.addEventListener('click', () => {
  running = false; started = false; elapsed = 0; flash = 0; keys.clear();
  dragging = false; reset.hidden = true; timer.textContent = '00:00';
  canvas.style.touchAction = 'pan-y'; setLabel(start, 'Start flight'); draw();
});
canvas.addEventListener('keydown', event => {
  const key = event.key.length === 1 ? event.key.toLowerCase() : event.key;
  if (running && ['ArrowUp','ArrowDown','ArrowLeft','ArrowRight','w','a','s','d'].includes(key)) {
    event.preventDefault(); keys.add(key);
  }
});
canvas.addEventListener('keyup', event => keys.delete(event.key.length === 1 ? event.key.toLowerCase() : event.key));
canvas.addEventListener('blur', () => keys.clear());
function steer(event) {
  const box = canvas.getBoundingClientRect();
  pilot.x = Math.max(24, Math.min(976, (event.clientX - box.left) / box.width * 1000));
  pilot.y = Math.max(30, Math.min(280, (event.clientY - box.top) / box.height * 310));
}
canvas.addEventListener('pointerdown', event => {
  if (!running) return;
  dragging = true; canvas.setPointerCapture(event.pointerId); steer(event);
});
canvas.addEventListener('pointermove', event => {if (dragging && running) steer(event);});
canvas.addEventListener('pointerup', () => {dragging = false;});
canvas.addEventListener('pointercancel', () => {dragging = false;});
new IntersectionObserver(([entry]) => {visible = entry.isIntersecting;}).observe(canvas);
background.onload = draw;
ship.onload = draw;
draw();
requestAnimationFrame(tick);

const translations = {
  'Features':'المميزات', 'Flight practice':'تدريب الطيران', 'Gameplay':'اللعب', 'AI Copilot':'المساعد الذكي', 'Team':'الفريق',
  'Get the game':'حمّل اللعبة', 'GODOT ARCADE PROJECT':'مشروع أركيد بمحرك Godot', 'GROUP 07':'المجموعة 07',
  'Two pilots. One galaxy.':'طيّاران. مجرّة واحدة.',
  'Team up for a fast-paced arcade space adventure. Survive escalating waves, navigate asteroid fields, and bring ASTRA along as your AI mission assistant.':'تعاون في مغامرة فضائية سريعة. واجه موجات متزايدة، واعبر حقول الكويكبات، واستعن بـ ASTRA مساعدك الذكي.',
  'Download game':'تحميل اللعبة', 'Watch gameplay':'شاهد اللعب', 'Formation':'التشكيل', 'Solo':'فردي', 'Duo':'ثنائي',
  'GENRE':'التصنيف', 'Arcade shooter':'أركيد فضائي', 'PLAYERS':'اللاعبون', '1–2 players':'لاعب أو لاعبان',
  'PLATFORMS':'الأنظمة', 'Windows & macOS':'ويندوز وماك', 'ENGINE':'المحرك', 'Godot 4':'Godot 4',
  '/ DOWNLOAD':'/ التحميل', 'Ready for launch?':'جاهز للإقلاع؟', 'Choose your platform and download the desktop build.':'اختر نظامك وحمّل نسخة الحاسوب.',
  'DOWNLOAD FOR':'تحميل لنظام', 'Windows':'ويندوز', 'macOS':'ماك',
  'Windows: open the .exe. macOS: extract the ZIP and open the app. ASTRA requires the backend service described below.':'ويندوز: افتح ملف exe. ماك: فك ضغط ZIP وافتح التطبيق. يحتاج ASTRA إلى خدمة الخادم الموضحة أدناه.',
  'Extract your ZIP, then open the game. ASTRA requires the backend service described below.':'فك ضغط الملف ثم افتح اللعبة. يحتاج ASTRA إلى خدمة الخادم الموضحة أدناه.',
  '/ GAME FEATURES':'/ مميزات اللعبة', 'Built for the flight':'مميزات الرحلة', 'An arcade loop designed for solo runs and co-op sessions.':'تجربة أركيد للعب الفردي والتعاوني.',
  'Solo & co-op':'فردي وتعاوني', 'Play alone, share a keyboard locally, or connect to a hosted multiplayer match.':'العب بمفردك أو مع صديق على نفس الجهاز أو عبر جلسة متعددة اللاعبين.',
  'Escalating waves':'موجات متصاعدة', 'Face changing enemy formations as the pace increases across waves.':'واجه تشكيلات متغيرة تزداد سرعتها مع الموجات.',
  'Asteroid fields':'حقول الكويكبات', 'Navigate scrolling terrain that adds hazards to the playfield.':'تنقل عبر تضاريس متحركة تضيف تحديات إلى ساحة اللعب.',
  'Arcade scoring':'النقاط', 'Track individual scores, lives, and your saved high score.':'تابع نقاط كل لاعب وحياته وأعلى نتيجة محفوظة.',
  'Keyboard controls':'التحكم بلوحة المفاتيح', 'Player 1 uses WASD and Space. Player 2 uses arrow keys and Enter.':'اللاعب الأول يستخدم WASD وSpace. اللاعب الثاني يستخدم الأسهم وEnter.',
  'Mission assistant':'مساعد المهمة', 'Ask ASTRA for context-aware guidance from the AI Copilot screen.':'اطلب إرشادات تراعي حالة اللعبة من شاشة المساعد الذكي.',
  '/ FLIGHT PRACTICE':'/ تدريب الطيران', 'Explore the flight deck':'جرّب قيادة السفينة',
  'Try a browser preview of the asteroid field. Start the flight and steer your ship.':'جرّب محاكاة حقل الكويكبات في المتصفح. ابدأ الرحلة ووجّه سفينتك.',
  'FIELD SIMULATOR':'محاكاة الحقل', 'Use arrow keys or drag across the field to steer.':'استخدم الأسهم أو اسحب داخل الحقل للتوجيه.',
  'Start flight':'ابدأ الرحلة', 'Pause flight':'أوقف الرحلة',
  'Resume flight':'تابع الرحلة', 'Reset':'إعادة ضبط',
  '/ GAMEPLAY DEMO':'/ فيديو اللعب', 'See the game in action':'شاهد اللعبة أثناء التشغيل', 'A recorded multiplayer gameplay session.':'تسجيل لجلسة لعب متعددة اللاعبين.',
  'Gameplay recording · 25 seconds':'تسجيل اللعب · 25 ثانية', 'Start · 0:00':'البداية · 0:00', 'Middle · 0:08':'المنتصف · 0:08', 'Finish · 0:16':'النهاية · 0:16',
  'Gameplay recording · 36 seconds':'تسجيل اللعب · 36 ثانية', 'Middle · 0:12':'المنتصف · 0:12', 'Finish · 0:24':'النهاية · 0:24',
  'Watch ASTRA respond to mission questions inside the game.':'شاهد ASTRA يجيب عن أسئلة المهمة داخل اللعبة.',
  'ASTRA demonstration · 42 seconds':'عرض ASTRA · 42 ثانية',
  '/ AI INTEGRATION':'/ دمج الذكاء الاصطناعي', 'MISSION ASSISTANT':'مساعد المهمة', 'Meet ASTRA':'تعرّف على ASTRA',
  'ASTRA uses GPT-OSS-20B through the Groq API. The Godot client sends mission context to a Python FastAPI backend, including the current wave, score, lives, and enemy count.':'يستخدم ASTRA نموذج GPT-OSS-20B عبر Groq. يرسل تطبيق Godot معلومات المهمة إلى خادم FastAPI بلغة Python، بما فيها الموجة والنقاط والحياة وعدد الأعداء.',
  'Open AI Copilot from the pause menu in solo or local play, or from the in-game button in online play. ASTRA uses that context to offer relevant guidance.':'افتح المساعد من قائمة الإيقاف في اللعب الفردي والمحلي، أو من الزر داخل اللعبة عند اللعب عبر الشبكة. يستخدم ASTRA معلومات المهمة لتقديم إرشادات مناسبة.',
  'Set up the AI backend':'إعداد خادم الذكاء الاصطناعي', 'AI demo':'عرض المساعد', 'ASTRA recording pending':'تسجيل ASTRA قيد الإضافة',
  'A short recording of the assistant in action will appear here.':'سيظهر هنا تسجيل قصير للمساعد أثناء العمل.',
  '/ THE TEAM':'/ الفريق', 'Mission crew':'طاقم المهمة', 'AI / LLM Integration':'دمج الذكاء الاصطناعي والنماذج اللغوية',
  'Rahaf Najah Ahmad Haj Ali':'رهف ناجح أحمد حج علي', 'Yousef Shabib':'يوسف شبيب', 'Yaqoob Hanbali':'يعقوب حنبلي', 'Masa Jaara':'ماسا جعارة',
  'UI/UX Designer':'مصممة واجهات وتجربة المستخدم', 'GDScript Developer & Integration Lead':'مطور GDScript ومسؤول الدمج',
  'Multiplayer Engineer':'مهندس اللعب المتعدد', 'AI Integration Engineer':'مهندسة دمج الذكاء الاصطناعي',
  'Team portraits will be added when available.':'ستضاف صور الفريق عند توفرها.',
  'Project contributor · role to be added':'مساهم في المشروع · سيضاف الدور لاحقاً',
  'Team portraits and individual roles can be updated when the crew details are available.':'ستضاف صور الفريق والأدوار الفردية عند توفرها.',
  '/ DEVELOPMENT NOTES':'/ ملاحظات التطوير', 'Challenges & solutions':'التحديات والحلول',
  'Multiplayer':'اللعب الجماعي', 'AI integration':'دمج الذكاء الاصطناعي',
  'Keeping multiplayer in sync':'مزامنة اللاعبين', 'The host runs the simulation and sends state snapshots to the client.':'يشغّل المضيف المحاكاة ويرسل تحديثات الحالة إلى اللاعب الآخر.',
  'Handling player disconnects':'التعامل مع انقطاع اللاعب',
  'When a player leaves, the game clears the match state and shows a disconnected screen so the remaining player can return to the menu.':'عند مغادرة لاعب، تمسح اللعبة حالة المباراة وتعرض شاشة الانقطاع ليتمكن اللاعب الآخر من العودة للقائمة.',
  'Restarting both players together':'إعادة تشغيل المباراة معاً',
  'The host handles restart requests and tells both game instances to start a fresh match with reset scores, lives, and waves.':'يتولى المضيف طلبات إعادة التشغيل ويخبر نسختي اللعبة ببدء مباراة جديدة بعد تصفير النقاط وإعادة الحياة والموجات.',
  'Personalizing AI responses':'تخصيص إجابات المساعد', 'ASTRA receives live mission context and maintains separate conversation histories for each player.':'يتلقى ASTRA معلومات المهمة ويحفظ محادثة مستقلة لكل لاعب.',
  'Handling service failures':'التعامل مع تعطل الخدمة', 'The backend limits request rates and caches responses, while the client handles timeouts and errors.':'يدير الخادم معدل الطلبات ويخزن الإجابات مؤقتاً، ويتعامل التطبيق مع انتهاء المهلة والأخطاء.',
  'Separating player input':'فصل إدخال اللاعبين', 'Local input is suppressed while a player interacts with the assistant.':'يتوقف إدخال اللعب المحلي أثناء تفاعل اللاعب مع المساعد.',
  'GitHub repository ↗':'مستودع GitHub ↗', 'Downloads':'التحميلات', 'Group 07 · Godot game project':'المجموعة 07 · مشروع لعبة Godot',
  'Course and team contact details to be added.':'ستضاف معلومات المساق والتواصل مع الفريق لاحقاً.'
};
let arabic = false;
const languageButton = document.querySelector('#language');
const originals = new WeakMap();
const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
while (walker.nextNode()) {
  const node = walker.currentNode;
  originals.set(node, node.nodeValue);
}
function translateNode(node) {
  const original = originals.get(node);
  if (!original) return;
  const key = original.trim();
  node.nodeValue = arabic && translations[key] ? original.replace(key, translations[key]) : original;
}
function setLabel(element, english) {
  element.textContent = english;
  const node = element.firstChild;
  originals.set(node, english);
  translateNode(node);
}
languageButton.addEventListener('click', () => {
  arabic = !arabic;
  document.documentElement.lang = arabic ? 'ar' : 'en';
  document.documentElement.dir = arabic ? 'rtl' : 'ltr';
  const nodes = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  while (nodes.nextNode()) {
    const node = nodes.currentNode;
    if (node.parentElement !== languageButton) translateNode(node);
  }
  languageButton.textContent = arabic ? 'English' : 'العربية';
  languageButton.setAttribute('aria-label', arabic ? 'Switch language to English' : 'Switch language to Arabic');
});

const hero = document.querySelector('.hero');
if (!motion.matches) {
  hero.addEventListener('pointermove', event => {
    if (event.pointerType !== 'mouse') return;
    const box = hero.getBoundingClientRect();
    const x = ((event.clientX - box.left) / box.width - .5) * 12;
    const y = ((event.clientY - box.top) / box.height - .5) * 10;
    stage.style.setProperty('--drift-x', x + 'px');
    stage.style.setProperty('--drift-y', y + 'px');
  });
  hero.addEventListener('pointerleave', () => {
    stage.style.removeProperty('--drift-x');
    stage.style.removeProperty('--drift-y');
  });
}
if ('IntersectionObserver' in window && !motion.matches) {
  const reveal = new IntersectionObserver(entries => {
    entries.forEach(entry => {
      if (entry.isIntersecting) {
        entry.target.classList.add('in-view');
        reveal.unobserve(entry.target);
      }
    });
  }, {rootMargin:'0px 0px 50px 0px'});
  document.querySelectorAll('.section').forEach(section => reveal.observe(section));
  document.body.classList.add('reveal-ready');
}
const header = document.querySelector('.site-header');
const navLinks = [...navigation.querySelectorAll('a')];
function updatePosition() {
  const max = document.documentElement.scrollHeight - innerHeight;
  header.style.setProperty('--scroll-progress', (max > 0 ? scrollY / max * 100 : 0) + '%');
  let active = '';
  navLinks.forEach(link => {
    const target = document.querySelector(link.getAttribute('href'));
    if (target && target.getBoundingClientRect().top < innerHeight * .4) active = link.hash;
  });
  navLinks.forEach(link => {
    if (link.hash === active) link.setAttribute('aria-current','location');
    else link.removeAttribute('aria-current');
  });
}
addEventListener('scroll', updatePosition, {passive:true});
addEventListener('resize', updatePosition);
updatePosition();
