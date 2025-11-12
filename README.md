# 🚀 Sistema IoT - Contador de Productos
### ESP32 + Firebase Realtime Database + Flutter

Sistema completo de monitoreo IoT en tiempo real con sincronización offline y control remoto.

---

## 📋 Requisitos Previos

### Hardware (Opcional - incluye simulador web)
- **ESP32 DevKit V1** (opcional, puedes usar el simulador)
- **Botón pulsador** + resistencia pull-up
- **Cable USB** para programación

### Software Necesario

#### Para ESP32:
- [Visual Studio Code](https://code.visualstudio.com/)
- [PlatformIO Extension](https://platformio.org/install/ide?install=vscode)
- Driver USB-Serial (CP210x o CH340)

#### Para Flutter App:
- [Flutter SDK](https://docs.flutter.dev/get-started/install) >= 3.0.0
- [Android Studio](https://developer.android.com/studio) (para compilar Android)
- Chrome o Edge (para ejecutar versión Web)

#### Firebase:
- Cuenta de Google
- Proyecto Firebase creado
- Realtime Database habilitada
- Firebase Authentication activada (Email/Password)

---

## 🔧 Instalación Rápida

### 1️⃣ Clonar Repositorio

```bash
git clone https://github.com/borrasca312/evaluacion-3-moviles-lot.git
cd evaluacion-3-moviles-lot
```

### 2️⃣ Configurar Firebase

1. **Crear proyecto en [Firebase Console](https://console.firebase.google.com)**
2. **Habilitar Realtime Database:**
   - Ir a Build → Realtime Database → Crear base de datos
   - Seleccionar región: us-central1
   - Modo: Bloqueado (configuraremos reglas después)

3. **Configurar Authentication:**
   - Ir a Build → Authentication → Get Started
   - Habilitar método: Email/Password
   - Crear usuario:
     - Email: `tu-email@ejemplo.com`
     - Password: `tu-password-seguro`

4. **Reglas de Seguridad:**
   ```json
   {
     "rules": {
       ".read": "auth != null",
       ".write": "auth != null",
       "contador": {
         ".validate": "newData.isNumber()"
       },
       "reset": {
         ".validate": "newData.isBoolean()"
       }
     }
   }
   ```

5. **Datos iniciales en Database:**
   ```json
   {
     "contador": 0,
     "reset": false
   }
   ```

### 3️⃣ Configurar ESP32 (Opcional)

1. **Abrir proyecto en VS Code**
2. **Crear archivo de credenciales:**
   ```bash
   cp src/secrets.h.template src/secrets.h
   ```

3. **Editar `src/secrets.h`** con tus datos:
   ```cpp
   #define WIFI_SSID "TU_RED_WIFI"
   #define WIFI_PASSWORD "TU_PASSWORD_WIFI"
   #define API_KEY "TU_FIREBASE_API_KEY"
   #define DATABASE_URL "https://TU_PROYECTO.firebaseio.com"
   #define USER_EMAIL "tu-email@ejemplo.com"
   #define USER_PASSWORD "tu-password"
   ```

4. **Compilar y subir:**
   - Conectar ESP32 por USB
   - Presionar `Ctrl+Alt+U` en VS Code
   - O ejecutar: `pio run --target upload`

### 4️⃣ Configurar Flutter App

1. **Navegar a carpeta:**
   ```bash
   cd contador_app
   ```

2. **Instalar dependencias:**
   ```bash
   flutter pub get
   ```

3. **Configurar Firebase en `lib/firebase_options.dart`:**
   - Obtener configuración desde Firebase Console
   - Reemplazar valores de `apiKey`, `projectId`, `databaseURL`, etc.

4. **Ejecutar app:**
   
   **Web:**
   ```bash
   flutter run -d chrome
   ```
   
   **Android:**
   ```bash
   flutter run -d android
   ```

---

## 🎮 Uso del Simulador (Sin Hardware)

**Forma más rápida de probar el sistema:**

1. **Abrir `simulador_esp32.html`** en navegador
2. **Presionar botón "PRESIONAR BOTÓN"** → Incrementa contador
3. **Ver actualización en Firebase panel** en tiempo real
4. **Probar modo offline:** Desconectar WiFi → Presionar botones → Reconectar
5. **Usar Flutter App simultáneamente** para ver sincronización

### Características del Simulador:
✅ Conexión REAL a Firebase (no es mock)  
✅ Modo offline con cola local  
✅ Monitor Serial con logs  
✅ Alerta visual cuando contador >= 10  
✅ Botón de reset manual  

---

## 📖 Documentación Completa

Ver **[INFORME_COMPLETO.md](INFORME_COMPLETO.md)** para:
- Arquitectura detallada del sistema
- Diagramas de flujo de datos
- Especificaciones técnicas completas
- Guía de seguridad ISO 27000
- Tests y validaciones
- Troubleshooting

---

## 🏗️ Estructura del Proyecto

```
evaluacion-3-moviles-lot/
├── src/
│   ├── main.cpp                    # Firmware ESP32
│   └── secrets.h.template          # Template de credenciales
├── contador_app/
│   ├── lib/
│   │   ├── main.dart              # App Flutter
│   │   └── screens/               # Pantallas (Login, Dashboard)
│   └── pubspec.yaml               # Dependencias
├── simulador_esp32.html           # Simulador web completo
├── platformio.ini                 # Config PlatformIO
├── INFORME_COMPLETO.md           # Documentación técnica
└── README.md                      # Este archivo
```

---

## 🔐 Seguridad

- **Autenticación obligatoria** (Firebase Auth)
- **Credenciales NO incluidas** en el código (usar `secrets.h`)
- **Comunicación HTTPS/TLS** para todas las conexiones
- **Reglas de Firebase** restringen acceso solo a usuarios autenticados
- **Cumplimiento ISO 27000** (ver informe completo)

⚠️ **IMPORTANTE:** Nunca subas `src/secrets.h` a Git. Está en `.gitignore` por seguridad.

---

## 🚀 Flujo de Operación

```
1. ESP32/Simulador presiona botón
         ↓
2. Incrementa contador local
         ↓
3. Escribe en Firebase: /contador = N+1
         ↓
4. Firebase notifica a clientes (PUSH)
         ↓
5. Flutter App actualiza UI automáticamente
         ↓
6. Si contador >= 10: Alerta visual roja
```

**Reset Remoto:**
```
1. Usuario presiona "REINICIAR" en Flutter
         ↓
2. Firebase: /reset = true
         ↓
3. ESP32 detecta cambio via Stream
         ↓
4. ESP32 resetea: /contador = 0, /reset = false
```

---

## 📊 Características Principales

✅ **Tiempo Real:** Latencia < 1 segundo  
✅ **Sincronización Offline:** Cola FIFO + Persistencia local  
✅ **Alertas Automáticas:** Visual cuando contador >= 10  
✅ **Control Remoto:** Reset desde app Flutter  
✅ **Multiplataforma:** Android + Web  
✅ **Simulador Incluido:** Prueba sin hardware  

---

## 🐛 Solución de Problemas

### Firebase no responde
```bash
# Verificar reglas en Firebase Console
# Crear datos iniciales: {"contador": 0, "reset": false}
```

### ESP32 no conecta WiFi
```bash
# Verificar SSID/Password en secrets.h
# Usar red 2.4GHz (ESP32 no soporta 5GHz)
```

### Flutter no compila
```bash
cd contador_app
flutter clean
flutter pub get
flutter run -d chrome
```

---

## 👥 Autor

**Ricardo Borrasca**  
Evaluación 3 - Desarrollo Móviles IoT

---

## 📄 Licencia

Proyecto educativo - Universidad

---

## 🔗 Enlaces Útiles

- [Documentación ESP32](https://docs.espressif.com/projects/esp-idf/)
- [Firebase Docs](https://firebase.google.com/docs)
- [Flutter Docs](https://docs.flutter.dev/)
- [PlatformIO](https://docs.platformio.org/)

---

**¿Necesitas ayuda?** Revisa el [INFORME_COMPLETO.md](INFORME_COMPLETO.md) para documentación técnica detallada.
