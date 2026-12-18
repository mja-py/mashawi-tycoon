// Online saves behind Google sign-in. window.godotCloud is the whole surface the game uses
// (scripts/core/cloud_save.gd); the provider behind it is Firebase (Auth + Firestore), loaded
// from Google's CDN only when cloud-config.js carries a config, so a local-only build pays
// nothing. `?dev=--cloud-fake` swaps in a provider kept in localStorage for the browser tests.
//
// The save itself stays the game's own JSON text. One document per player:
//   saves/<uid> = { text, saved_at, day, money }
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
	var state = { available: !!cfg || fake, status: (cfg || fake) ? 'signed_out' : 'off', name: '', remote: null, loaded: false, error: '' };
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
	function start() {
		if (!state.available) { return Promise.reject(new Error('off')); }
		if (!starting) {
			backend = fake ? fakeBackend() : firebaseBackend();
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
			if (state.error) { state.error = ''; emit(); }
		}).catch(function () { pending = pending || rec; fail('write'); });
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
		box.appendChild(title); box.appendChild(text); box.appendChild(go); box.appendChild(cancel); box.appendChild(note);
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
