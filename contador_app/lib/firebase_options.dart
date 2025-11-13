// CONFIGURACIÓN DE FIREBASE
// Reemplaza estos valores con los de tu proyecto Firebase

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  // Configuración para Web
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyB48_KRDa4gLw8XSBP9YAKjABYAJKVw0Fs',
    appId: '1:TU_APP_ID:web:TU_WEB_ID',
    messagingSenderId: 'TU_SENDER_ID',
    projectId: 'esp32-6c622',
    authDomain: 'esp32-6c622.firebaseapp.com',
    databaseURL: 'https://esp32-6c622-default-rtdb.firebaseio.com',
    storageBucket: 'esp32-6c622.appspot.com',
  );

  // Configuración para Android
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyB48_KRDa4gLw8XSBP9YAKjABYAJKVw0Fs',
    appId: '1:TU_APP_ID:android:TU_ANDROID_ID',
    messagingSenderId: 'TU_SENDER_ID',
    projectId: 'esp32-6c622',
    authDomain: 'esp32-6c622.firebaseapp.com',
    databaseURL: 'https://esp32-6c622-default-rtdb.firebaseio.com',
    storageBucket: 'esp32-6c622.appspot.com',
  );

  // Configuración para iOS
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'TU_IOS_API_KEY',
    appId: '1:TU_APP_ID:ios:TU_IOS_ID',
    messagingSenderId: 'TU_SENDER_ID',
    projectId: 'esp32-6c622',
    authDomain: 'esp32-6c622.firebaseapp.com',
    databaseURL: 'https://esp32-6c622-default-rtdb.firebaseio.com',
    storageBucket: 'esp32-6c622.appspot.com',
    iosBundleId: 'com.example.contadorApp',
  );

  // Configuración para macOS
  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'TU_MACOS_API_KEY',
    appId: '1:TU_APP_ID:ios:TU_MACOS_ID',
    messagingSenderId: 'TU_SENDER_ID',
    projectId: 'esp32-6c622',
    authDomain: 'esp32-6c622.firebaseapp.com',
    databaseURL: 'https://esp32-6c622-default-rtdb.firebaseio.com',
    storageBucket: 'esp32-6c622.appspot.com',
    iosBundleId: 'com.example.contadorApp',
  );
}
