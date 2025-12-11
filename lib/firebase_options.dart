import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDBSbh1BU_npfrYVai8LCQKjSEfPgdUi6Y',
    appId: '1:730584972686:web:xxxxxxxxxxxxxxxxxxxxxx', // Replace with your actual web appId if available
    messagingSenderId: '730584972686',
    projectId: 'kamai-6bf9b',
    authDomain: 'kamai-6bf9b.firebasestorage.app',
    storageBucket: 'kamai-6bf9b.firebasestorage.app',
    measurementId: 'G-XXXXXXXXXX', // Replace with your measurement ID if available
  );

  static const FirebaseOptions android = FirebaseOptions(
    
    apiKey: 'AIzaSyDBSbh1BU_npfrYVai8LCQKjSEfPgdUi6Y',
    appId: '1:730584972686:android:8a25ab6ca2f846d408b8df',
    messagingSenderId: '730584972686',
    projectId: 'kamai-6bf9b',
    storageBucket: 'kamai-6bf9b.firebasestorage.app',
  );
}