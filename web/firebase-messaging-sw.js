importScripts("https://www.gstatic.com/firebasejs/13.1.0/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/13.1.0/firebase-messaging-compat.js");

// Ganti nilai di bawah ini dengan firebaseConfig Web dari Firebase Console
// (Project Settings -> Your apps -> Web app -> SDK setup and configuration)
firebase.initializeApp({
  apiKey: "AIzaSyAYsydZYIWHgXFORjvQYaNSznz6XrJf2Gc",
  authDomain: "kosfinder-web.firebaseapp.com",
  projectId: "kosfinder-web",
  storageBucket: "kosfinder-web.firebasestorage.app",
  messagingSenderId: "909580234783",
  appId: "1:909580234783:web:9ad41dab1967e44500e52a",
  measurementId: "G-HMNPD8899L",
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  console.log("[firebase-messaging-sw.js] Background message:", payload);
  const title = payload.notification?.title || "KosFinder";
  const options = {
    body: payload.notification?.body || "Ada notifikasi baru.",
    icon: "/icons/Icon-192.png",
  };
  self.registration.showNotification(title, options);
});
