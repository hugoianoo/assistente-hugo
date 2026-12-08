// Configuração do Firebase (projeto assistente-hugo).
// Estas chaves identificam o projeto; quem protege os dados são as regras
// do Firestore (firestore.rules) e o login.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      TargetPlatform.iOS || TargetPlatform.macOS => apple,
      _ => web, // Windows e Linux usam a configuração web
    };
  }

  static const web = FirebaseOptions(
    apiKey: 'AIzaSyA5BCERBvkgIbIJcqnlhYdjadDwLRrzh6s',
    appId: '1:555580288592:web:f9354dd2f44c09e0d32b55',
    messagingSenderId: '555580288592',
    projectId: 'assistente-hugo',
    authDomain: 'assistente-hugo.firebaseapp.com',
    storageBucket: 'assistente-hugo.firebasestorage.app',
  );

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyBCEZZCOTlOlxFhsGHtucnoGe4gm2Q8yc8',
    appId: '1:555580288592:android:9b3abad6a29b83a3d32b55',
    messagingSenderId: '555580288592',
    projectId: 'assistente-hugo',
    storageBucket: 'assistente-hugo.firebasestorage.app',
  );

  static const apple = FirebaseOptions(
    apiKey: 'AIzaSyBmDcAsFmS9i8AJGZ78hs4PgM90gdghqCE',
    appId: '1:555580288592:ios:33fe6846cade8407d32b55',
    messagingSenderId: '555580288592',
    projectId: 'assistente-hugo',
    storageBucket: 'assistente-hugo.firebasestorage.app',
    iosBundleId: 'com.hugo.assistenteHugo',
  );
}
