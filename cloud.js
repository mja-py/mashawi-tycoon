// Online backup behind Google sign-in. The game always saves on the device first and plays without a
// connection; this only keeps a copy. window.godotCloud is the whole surface the game uses
// (scripts/core/cloud_save.gd). The provider behind it is chosen by cloud-config.js:
//   { provider: 'site', api: '/api/', privacy: '/privacy/' }
//                                        the studio site's own functions (cybergyr.com): sign-in is a trip to
//                                        Google and back, the session is an HttpOnly cookie, this page holds no token
//   { apiKey: ..., projectId: ... }      Firebase (Auth + Firestore), loaded from Google's CDN
//   null                                 off: no button, nothing loaded
// `?dev=--cloud-fake` swaps in a provider kept in localStorage for the browser tests.
//
// The save itself stays the game's own JSON text. One record per player:
//   { text, saved_at, day, money }
(function () {
	'use strict';
	var SDK = 'https://www.gstatic.com/firebasejs/10.14.1/';
	var cfg = window.MASHAWI_CLOUD || null;
	var dev = '';
	try { dev = new URLSearchParams(location.search).get('dev') || ''; } catch (e) {}
	var fake = /(^|\s)--cloud-fake(\s|$)/.test(dev);
	// status: off (no provider) | signed_out | signing_in | signed_in | error
	// remote: the stored save's {saved_at, day, money}, null when the player has none;
	// loaded: the remote has been read since signing in (only then may the game compare).
	// synced: the saved_at of the save this device last stored online (kept across visits). When the stored
	// save still is that one, this device is simply ahead of it (it played offline) and may upload without asking.
	var K_SYNC = 'mashawi_cloud_synced';
	function lastSynced() { try { return Number(localStorage.getItem(K_SYNC)) || 0; } catch (e) { return 0; } }
	var state = { available: !!cfg || fake, status: (cfg || fake) ? 'signed_out' : 'off', name: '', remote: null, loaded: false, error: '', synced: lastSynced() };
	var remoteText = '';
	var backend = null;
	var starting = null;
	var pending = null;
	var timer = 0;

	function emit() {
		if (window.godotCloudNotify) { try { window.godotCloudNotify(JSON.stringify(state)); } catch (e) {} }
	}
	function fail(code) {
		state.error = String(code || 'error');
		if (state.status === 'signing_in') { state.status = 'signed_out'; }
		emit();
	}
	function meta(rec) {
		return rec && typeof rec.text === 'string' && rec.text
			? { saved_at: Number(rec.saved_at) || 0, day: Number(rec.day) || 1, money: Number(rec.money) || 0 } : null;
	}
	function signedIn(name) {
		state.status = 'signed_in'; state.name = name || ''; state.error = ''; state.loaded = false;
		emit();
		return backend.read().then(function (rec) {
			remoteText = rec && typeof rec.text === 'string' ? rec.text : '';
			state.remote = meta(rec); state.loaded = true; emit();
		}).catch(function () { fail('read'); });
	}
	function signedOut() {
		state.status = 'signed_out'; state.name = ''; state.remote = null; state.loaded = false; remoteText = '';
		state.synced = 0; try { localStorage.removeItem(K_SYNC); } catch (e) {}
		emit();
	}

	// ---- providers: { start(onUser) , signIn(), signOut(), read(), write(rec) }
	function fakeBackend() {
		var K_USER = 'mashawi_cloud_fake_user', K_SAVE = 'mashawi_cloud_fake_save';
		var onUser = null;
		return {
			start: function (cb) { onUser = cb; cb(localStorage.getItem(K_USER) || null); return Promise.resolve(); },
			signIn: function () { localStorage.setItem(K_USER, 'Test Player'); onUser('Test Player'); return Promise.resolve(); },
			signOut: function () { localStorage.removeItem(K_USER); onUser(null); return Promise.resolve(); },
			read: function () { var t = localStorage.getItem(K_SAVE); return Promise.resolve(t ? JSON.parse(t) : null); },
			write: function (rec) { localStorage.setItem(K_SAVE, JSON.stringify(rec)); return Promise.resolve(); }
		};
	}
	function firebaseBackend() {
		var fb = {}, auth = null, db = null, uid = '';
		return {
			start: function (cb) {
				return Promise.all([import(SDK + 'firebase-app.js'), import(SDK + 'firebase-auth.js'), import(SDK + 'firebase-firestore.js')]).then(function (m) {
					fb.app = m[0]; fb.auth = m[1]; fb.store = m[2];
					var app = fb.app.initializeApp(cfg);
					auth = fb.auth.getAuth(app);
					db = fb.store.getFirestore(app);
					fb.auth.onAuthStateChanged(auth, function (user) {
						uid = user ? user.uid : '';
						// the first name only: enough to show who is signed in, nothing is stored
						cb(user ? String(user.displayName || 'Google').split(' ')[0] : null);
					});
				});
			},
			signIn: function () { return fb.auth.signInWithPopup(auth, new fb.auth.GoogleAuthProvider()); },
			signOut: function () { return fb.auth.signOut(auth); },
			read: function () {
				return fb.store.getDoc(fb.store.doc(db, 'saves', uid)).then(function (snap) { return snap.exists() ? snap.data() : null; });
			},
			write: function (rec) { return fb.store.setDoc(fb.store.doc(db, 'saves', uid), rec); }
		};
	}
	// The studio site's own backup. Nothing here can read the session: the browser sends its cookie by itself.
	function siteBackend() {
		var api = String(cfg.api || '/api/'), K_NAME = 'mashawi_cloud_site_name', onUser = null;
		function call(method, path, body) {
			var opt = { method: method, credentials: 'same-origin', cache: 'no-store', headers: { 'X-CG': '1' } };
			if (body !== undefined) { opt.body = JSON.stringify(body); opt.headers['Content-Type'] = 'application/json'; }
			return fetch(api + path, opt);
		}
		function remembered() { try { return localStorage.getItem(K_NAME); } catch (e) { return null; } }
		function check() {
			// no connection: do not even ask (the `online` event below asks when it returns)
			if (navigator.onLine === false) { return Promise.reject(new Error('offline')); }
			return call('GET', 'me').then(function (r) { if (!r.ok) { throw new Error('me'); } return r.json(); }).then(function (me) {
				if (me && me.available === false && !me.signed_in) { state.available = false; state.status = 'off'; emit(); return; }
				var name = me && me.signed_in ? String(me.name || 'Google') : null;
				try { if (name) { localStorage.setItem(K_NAME, name); } else { localStorage.removeItem(K_NAME); } } catch (e) {}
				onUser(name);
			});
		}
		return {
			start: function (cb) {
				onUser = cb;
				// a sign-in that did not finish comes back with a note in the address: drop it, the button is still there
				if (/^#signin=/.test(location.hash)) { try { history.replaceState(null, '', location.pathname + location.search); } catch (e) {} }
				// back on a connection: ask again who is signed in and read the stored save; the game then compares.
				// Whatever was waiting to be sent is dropped first, so nothing is stored before that comparison.
				window.addEventListener('online', function () { pending = null; check().catch(function () {}); });
				return check().catch(function () {
					// no connection: the game plays on from the device. A player who was signed in stays shown as
					// signed in (the read fails quietly) and the backup catches up when the connection returns.
					onUser(remembered());
				});
			},
			// A full-page trip to Google and back (a pop-up cannot report back across the site's opener policy, and
			// phones turn pop-ups into tabs). The game's save is already on the device. From inside the studio
			// page's frame the whole window goes, and the game comes back as its own page.
			signIn: function () {
				// ask first: without a connection the trip would leave the player on the browser's error page
				return call('GET', 'me').then(function (r) { if (!r.ok) { throw new Error('me'); } return r.json(); }).then(function (me) {
					if (!me || me.available !== true) { throw new Error('off'); }
					var to = api + 'auth/login?back=' + encodeURIComponent(location.pathname);
					var w = window; try { if (window.top !== window && window.top.location.origin === location.origin) { w = window.top; } } catch (e) {}
					w.location.assign(to);
					return new Promise(function () {});
				});
			},
			signOut: function () {
				return call('POST', 'auth/logout').then(function (r) { if (!r.ok) { throw new Error('logout'); } try { localStorage.removeItem(K_NAME); } catch (e) {} onUser(null); });
			},
			read: function () {
				return call('GET', 'save?game=mashawi').then(function (r) {
					if (r.status === 204) { return null; }
					if (!r.ok) { throw new Error('read'); }
					return r.json();
				});
			},
			write: function (rec) {
				return call('PUT', 'save?game=mashawi', rec).then(function (r) { if (!r.ok) { throw new Error('write'); } });
			}
		};
	}
	function start() {
		if (!state.available) { return Promise.reject(new Error('off')); }
		if (!starting) {
			backend = fake ? fakeBackend() : (cfg && cfg.provider === 'site') ? siteBackend() : firebaseBackend();
			starting = backend.start(function (name) { if (name) { signedIn(name); } else { signedOut(); } })
				.catch(function (e) { starting = null; fail('load'); throw e; });
		}
		return starting;
	}

	function flush() {
		clearTimeout(timer); timer = 0;
		if (!pending || state.status !== 'signed_in' || !backend) { return; }
		var rec = pending; pending = null;
		backend.write(rec).then(function () {
			remoteText = rec.text; state.remote = meta(rec); // quiet: the game already has this save
			state.synced = rec.saved_at; try { localStorage.setItem(K_SYNC, String(rec.saved_at)); } catch (e) {}
			if (state.error) { state.error = ''; emit(); }
		}).catch(function () {
			pending = pending || rec;
			// told once: the game answers a failed send by sending again, and without a connection that would never end.
			// The next save, or the connection coming back, tries again.
			if (state.error !== 'write') { fail('write'); }
		});
	}

	// ---- the sign-in card: a real DOM button, so the browser sees a real tap and allows the
	// Google pop-up (a tap on the canvas reaches the game a frame later, which Safari may refuse).
	var card = null;
	function closeCard() { if (card) { card.remove(); card = null; } }
	function openCard(lang) {
		closeCard();
		var ar = lang === 'ar';
		card = document.createElement('div');
		card.id = 'cloud-card';
		card.dir = ar ? 'rtl' : 'ltr';
		card.style.cssText = 'position:fixed;inset:0;z-index:50;display:flex;align-items:center;justify-content:center;background:rgba(5,23,31,.72);font-family:inherit;';
		var box = document.createElement('div');
		box.style.cssText = 'background:#f1dfbd;color:#33302a;border:2px solid #a58258;border-radius:14px;padding:18px 20px;max-width:min(92vw,420px);text-align:center;box-shadow:0 10px 30px rgba(0,0,0,.35);';
		var title = document.createElement('div');
		title.style.cssText = 'font-size:20px;font-weight:700;margin-bottom:6px;';
		title.textContent = ar ? 'حفظ على الإنترنت' : 'Online save';
		var text = document.createElement('div');
		text.style.cssText = 'font-size:15px;line-height:1.5;margin-bottom:14px;';
		text.textContent = ar ? 'سجّل دخولك بحساب Google عشان محلك ينحفظ وتكمل لعبك من أي جهاز.' : 'Sign in with Google to keep your stand safe and carry on from any device.';
		var note = document.createElement('div');
		note.id = 'cloud-note';
		note.style.cssText = 'font-size:13px;min-height:18px;color:#a3452f;margin-top:8px;';
		var go = document.createElement('button');
		go.id = 'cloud-go';
		go.style.cssText = 'display:block;width:100%;min-height:48px;border:0;border-radius:10px;background:#2f6b55;color:#fff;font:inherit;font-size:17px;font-weight:700;margin-bottom:8px;';
		go.textContent = ar ? 'المتابعة بحساب Google' : 'Continue with Google';
		var cancel = document.createElement('button');
		cancel.id = 'cloud-cancel';
		cancel.style.cssText = 'display:block;width:100%;min-height:44px;border:2px solid #a58258;border-radius:10px;background:transparent;color:#33302a;font:inherit;font-size:15px;';
		cancel.textContent = ar ? 'مب الحين' : 'Not now';
		go.addEventListener('click', function () {
			go.disabled = true; note.textContent = '';
			state.status = 'signing_in'; emit();
			start().then(function () { return backend.signIn(); }).then(closeCard).catch(function (e) {
				go.disabled = false;
				var code = e && e.code ? String(e.code) : '';
				note.textContent = /popup-blocked/.test(code) ? (ar ? 'اسمح بالنوافذ المنبثقة وجرّب مرة ثانية.' : 'Allow pop-ups for this site and try again.')
					: /popup-closed|cancelled/.test(code) ? '' : (ar ? 'ما قدرنا نوصل. جرّب مرة ثانية.' : 'Could not connect. Try again.');
				fail(code || 'signin');
			});
		});
		cancel.addEventListener('click', closeCard);
		box.appendChild(title); box.appendChild(text); box.appendChild(go); box.appendChild(cancel);
		// what is kept, and how to delete it: the site's own page, opened beside the game
		if (cfg && typeof cfg.privacy === 'string' && /^\/[a-z0-9/_-]*$/.test(cfg.privacy)) {
			var more = document.createElement('a');
			more.id = 'cloud-privacy'; more.href = cfg.privacy; more.target = '_blank'; more.rel = 'noopener';
			more.style.cssText = 'display:inline-block;min-height:44px;line-height:44px;padding:0 10px;font-size:14px;color:#2f6b55;';
			more.textContent = ar ? 'ما الذي نحتفظ به؟' : 'What do we keep?';
			box.appendChild(more);
		}
		box.appendChild(note);
		card.appendChild(box);
		document.body.appendChild(card);
	}

	window.godotCloud = {
		snapshot: function () { return JSON.stringify(state); },
		// The stored save's text ('' when none), once state.loaded is true.
		remoteText: function () { return remoteText; },
		prompt: function (lang) { if (state.available) { openCard(lang); } },
		signOut: function () { clearTimeout(timer); pending = null; if (backend) { backend.signOut().catch(function () { fail('signout'); }); } },
		// Store the game's save. Batched: a prep screen saves several times in a row.
		push: function (text, savedAt, day, money) {
			if (state.status !== 'signed_in' || typeof text !== 'string' || !text) { return; }
			// The stamp is read from the save itself. A number handed over by the game arrives as a 32-bit float,
			// which for a Unix time is about two minutes coarse: the stored copy then looked newer or older than
			// the very save it came from, and the player was asked to choose between a stand and itself.
			try {
				var own = JSON.parse(text);
				if (own && typeof own.saved_at === 'number') { savedAt = own.saved_at; day = own.day; money = own.money; }
			} catch (e) {}
			pending = { text: text, saved_at: Number(savedAt) || 0, day: Number(day) || 1, money: Number(money) || 0 };
			clearTimeout(timer); timer = setTimeout(flush, 1500);
		},
		flush: flush
	};
	document.addEventListener('visibilitychange', function () { if (document.hidden) { flush(); } });
	// A returning player is recognised without a tap: the provider restores the session.
	if (state.available) {
		window.addEventListener('godot-ready', function () { start().catch(function () {}); }, { once: true });
	}
}());
