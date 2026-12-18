// Online backup behind Google sign-in (optional). While this is null the game is local-only
// and shows no sign-in button.
//
// On cybergyr.com the studio site's build replaces this file with
//     window.MASHAWI_CLOUD = { provider: 'site', api: '/api/' };
// and its own functions do the sign-in and keep the copy (the site's README, "Online backups").
// The rest of this file is the other provider, Firebase, for a host without such functions.
//
// To switch it on (about ten minutes, free tier):
//   1. https://console.firebase.google.com > Add project.
//   2. Build > Authentication > Sign-in method > Google > Enable.
//   3. Authentication > Settings > Authorized domains > add the site's domain
//      (for GitHub Pages: <user>.github.io; add the shop's domain too if the game is embedded).
//   4. Build > Firestore Database > Create database (production mode), then paste these rules:
//        rules_version = '2';
//        service cloud.firestore {
//          match /databases/{database}/documents {
//            match /saves/{uid} {
//              allow read: if request.auth != null && request.auth.uid == uid;
//              allow write: if request.auth != null && request.auth.uid == uid
//                && request.resource.data.text.size() < 600000;
//            }
//          }
//        }
//   5. Project settings > Your apps > Web app > copy the config values below.
// These values are public identifiers, not secrets: the rules above are what protect the data.
// Each player's save is stored under their own Google account id; no email or name is stored.
//
// window.MASHAWI_CLOUD = { apiKey: "...", authDomain: "...", projectId: "...", appId: "..." };
window.MASHAWI_CLOUD = null;
