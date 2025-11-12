#include <Arduino.h>
#include <WiFi.h>
#include <Firebase_ESP_Client.h>
#include <Preferences.h>
#include "addons/TokenHelper.h"
#include "addons/RTDBHelper.h"
#include "secrets.h"

// ====================================
// CONFIGURACIÓN DEL HARDWARE
// ====================================
#define BUTTON_PIN 4 // Pin del botón (GPIO4) - ajusta según tu conexión
#define LED_PIN 2    // LED integrado para indicar actividad

// ====================================
// ALMACENAMIENTO TEMPORAL (OFFLINE)
// ====================================
#define MAX_PENDING_EVENTS 100 // Máximo de eventos en cola
Preferences preferences;

// Cola FIFO para almacenar pulsaciones offline
struct PendingEvent
{
    unsigned long timestamp;
    bool valid;
};
PendingEvent pendingQueue[MAX_PENDING_EVENTS];
int queueHead = 0;
int queueTail = 0;
int queueCount = 0;

// Último contador conocido (cache local)
int localContador = 0;
bool hasLocalCache = false;

// ====================================
// VARIABLES GLOBALES
// ====================================
FirebaseData fbdo;
FirebaseAuth auth;
FirebaseConfig config;

bool signupOK = false;
unsigned long lastButtonPress = 0;
const unsigned long debounceDelay = 300; // Debounce de 300ms
int lastButtonState = HIGH;
int currentButtonState = HIGH;

// Variables para el stream de reset
FirebaseData streamFbdo;
volatile bool resetRequested = false;

// Control de reconexión
bool wasConnected = false;
unsigned long lastConnectionCheck = 0;
const unsigned long connectionCheckInterval = 5000; // Revisar cada 5s

// ====================================
// FUNCIONES DE ALMACENAMIENTO TEMPORAL
// ====================================

// Agregar evento a la cola
bool addPendingEvent(unsigned long timestamp)
{
    if (queueCount >= MAX_PENDING_EVENTS)
    {
        Serial.println("⚠ Cola llena, evento descartado");
        return false;
    }

    pendingQueue[queueTail].timestamp = timestamp;
    pendingQueue[queueTail].valid = true;
    queueTail = (queueTail + 1) % MAX_PENDING_EVENTS;
    queueCount++;

    Serial.print("📦 Evento almacenado en cola [");
    Serial.print(queueCount);
    Serial.println(" pendientes]");
    return true;
}

// Obtener siguiente evento de la cola
bool getNextPendingEvent(PendingEvent *event)
{
    if (queueCount == 0)
    {
        return false;
    }

    *event = pendingQueue[queueHead];
    queueHead = (queueHead + 1) % MAX_PENDING_EVENTS;
    queueCount--;
    return true;
}

// Guardar contador en memoria persistente
void saveLocalContador(int contador)
{
    preferences.begin("contador", false);
    preferences.putInt("valor", contador);
    preferences.end();
    localContador = contador;
    hasLocalCache = true;
    Serial.print("💾 Contador guardado localmente: ");
    Serial.println(contador);
}

// Cargar contador desde memoria persistente
int loadLocalContador()
{
    preferences.begin("contador", true);
    int valor = preferences.getInt("valor", 0);
    preferences.end();
    hasLocalCache = true;
    localContador = valor;
    Serial.print("📂 Contador cargado desde memoria: ");
    Serial.println(valor);
    return valor;
}

// Sincronizar eventos pendientes
void syncPendingEvents()
{
    if (queueCount == 0)
        return;

    Serial.println("\n🔄 Iniciando sincronización de eventos pendientes...");

    int syncCount = 0;
    PendingEvent event;

    while (getNextPendingEvent(&event))
    {
        if (event.valid)
        {
            localContador++;

            if (Firebase.RTDB.setInt(&fbdo, "/contador", localContador))
            {
                syncCount++;
                Serial.print("  ✓ Evento sincronizado [");
                Serial.print(syncCount);
                Serial.println("]");
            }
            else
            {
                Serial.println("  ✗ Error sincronizando, reinsertando...");
                // Reinsertar al frente de la cola
                queueHead = (queueHead - 1 + MAX_PENDING_EVENTS) % MAX_PENDING_EVENTS;
                queueCount++;
                break;
            }

            delay(100); // Pequeña pausa entre sincronizaciones
        }
    }

    if (syncCount > 0)
    {
        Serial.print("✅ Sincronización completa: ");
        Serial.print(syncCount);
        Serial.println(" eventos");
        saveLocalContador(localContador);
    }
}

// ====================================
// FUNCIÓN DE CALLBACK PARA STREAM
// ====================================
void streamCallback(FirebaseStream data)
{
    Serial.println("Stream callback activado:");
    Serial.print("Ruta: ");
    Serial.println(data.dataPath());
    Serial.print("Tipo: ");
    Serial.println(data.dataType());

    if (data.dataPath() == "/reset")
    {
        if (data.dataType() == "boolean" || data.dataType() == "int")
        {
            bool resetValue = data.boolData();
            Serial.print("Señal de reset recibida: ");
            Serial.println(resetValue);

            if (resetValue)
            {
                resetRequested = true;
                digitalWrite(LED_PIN, HIGH);
                delay(200);
                digitalWrite(LED_PIN, LOW);
            }
        }
    }
}

void streamTimeoutCallback(bool timeout)
{
    if (timeout)
    {
        Serial.println("Stream timeout, se reconectará automáticamente...");
    }
}

// ====================================
// SETUP
// ====================================
void setup()
{
    Serial.begin(115200);
    delay(1000);

    // Configurar pines
    pinMode(BUTTON_PIN, INPUT_PULLUP);
    pinMode(LED_PIN, OUTPUT);
    digitalWrite(LED_PIN, LOW);

    Serial.println("\n=================================");
    Serial.println("ESP32 - Contador de Productos");
    Serial.println("Sistema IoT con Firebase RTDB");
    Serial.println("=================================\n");

    // Conectar WiFi
    Serial.print("Conectando a WiFi: ");
    Serial.println(WIFI_SSID);
    WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

    int wifiAttempts = 0;
    while (WiFi.status() != WL_CONNECTED && wifiAttempts < 20)
    {
        delay(500);
        Serial.print(".");
        wifiAttempts++;
    }

    if (WiFi.status() != WL_CONNECTED)
    {
        Serial.println("\n¡Error! No se pudo conectar a WiFi.");
        Serial.println("Verifica SSID y PASSWORD en secrets.h");
        while (1)
        {
            digitalWrite(LED_PIN, HIGH);
            delay(200);
            digitalWrite(LED_PIN, LOW);
            delay(200);
        }
    }

    Serial.println("\n✓ WiFi conectado");
    Serial.print("Dirección IP: ");
    Serial.println(WiFi.localIP());

    // Cargar contador desde memoria persistente
    loadLocalContador();
    Serial.print("Eventos pendientes en cola: ");
    Serial.println(queueCount);

    // Configurar Firebase
    config.api_key = "AIzaSyB48_KRDa4gLw8XSBP9YAKjABYAJKVw0Fs";
    config.database_url = "https://esp32-6c622-default-rtdb.firebaseio.com";

    // Configurar autenticación
    auth.user.email = "ricardo3123122@gmail.com";
    auth.user.password = "123456789";

    // Configurar token helper
    config.token_status_callback = tokenStatusCallback;

    Serial.println("\nIniciando conexión con Firebase...");
    Firebase.begin(&config, &auth);
    Firebase.reconnectWiFi(true);

    // Esperar autenticación
    Serial.println("Autenticando con Firebase Auth...");
    unsigned long authStart = millis();
    while (!Firebase.ready() && (millis() - authStart) < 10000)
    {
        delay(100);
        Serial.print(".");
    }

    if (Firebase.ready())
    {
        Serial.println("\n✓ Firebase conectado y autenticado");
        signupOK = true;
        wasConnected = true;

        // Sincronizar eventos pendientes antes de continuar
        if (queueCount > 0)
        {
            Serial.println("\n⚠ Eventos pendientes detectados, sincronizando...");
            syncPendingEvents();
        }

        // Leer contador actual de Firebase y actualizar cache local
        if (Firebase.RTDB.getInt(&fbdo, "/contador"))
        {
            int remoteCount = fbdo.intData();
            localContador = remoteCount;
            saveLocalContador(localContador);
            Serial.print("Contador remoto sincronizado: ");
            Serial.println(remoteCount);
        }
        else
        {
            Serial.println("Inicializando contador en 0...");
            Firebase.RTDB.setInt(&fbdo, "/contador", 0);
            saveLocalContador(0);
        }

        // Inicializar señal de reset
        Firebase.RTDB.setBool(&fbdo, "/reset", false);

        // Configurar stream para escuchar cambios en /reset
        if (!Firebase.RTDB.beginStream(&streamFbdo, "/reset"))
        {
            Serial.println("Error al iniciar stream:");
            Serial.println(streamFbdo.errorReason());
        }
        else
        {
            Serial.println("✓ Stream de reset iniciado");
            Firebase.RTDB.setStreamCallback(&streamFbdo, streamCallback, streamTimeoutCallback);
        }

        digitalWrite(LED_PIN, HIGH);
        delay(1000);
        digitalWrite(LED_PIN, LOW);

        Serial.println("\n=================================");
        Serial.println("Sistema listo para operar");
        Serial.println("Presiona el botón para incrementar");
        Serial.println("=================================\n");
    }
    else
    {
        Serial.println("\n¡Error! No se pudo conectar a Firebase");
        Serial.println("Verifica API_KEY, DATABASE_URL y credenciales en secrets.h");
        while (1)
        {
            digitalWrite(LED_PIN, HIGH);
            delay(100);
            digitalWrite(LED_PIN, LOW);
            delay(100);
        }
    }
}

// ====================================
// LOOP PRINCIPAL
// ====================================
void loop()
{
    // Verificar estado de conexión periódicamente
    unsigned long currentTime = millis();
    if (currentTime - lastConnectionCheck > connectionCheckInterval)
    {
        lastConnectionCheck = currentTime;

        bool isConnected = WiFi.status() == WL_CONNECTED && Firebase.ready();

        // Detectar reconexión
        if (isConnected && !wasConnected)
        {
            Serial.println("\n🔄 RECONEXIÓN DETECTADA");
            wasConnected = true;
            signupOK = true;

            // Sincronizar eventos pendientes
            if (queueCount > 0)
            {
                Serial.println("Sincronizando eventos offline...");
                syncPendingEvents();
            }

            // Actualizar cache local desde Firebase
            if (Firebase.RTDB.getInt(&fbdo, "/contador"))
            {
                localContador = fbdo.intData();
                saveLocalContador(localContador);
            }

            // Reactivar stream
            if (!Firebase.RTDB.beginStream(&streamFbdo, "/reset"))
            {
                Serial.println("Error reiniciando stream");
            }
            else
            {
                Firebase.RTDB.setStreamCallback(&streamFbdo, streamCallback, streamTimeoutCallback);
                Serial.println("✓ Stream reactivado");
            }
        }
        else if (!isConnected && wasConnected)
        {
            Serial.println("\n⚠ CONEXIÓN PERDIDA - Modo offline activado");
            wasConnected = false;
            signupOK = false;
        }
    }

    if (!signupOK)
    {
        // Modo offline: aún podemos detectar botones
        currentButtonState = digitalRead(BUTTON_PIN);

        if (currentButtonState == LOW && lastButtonState == HIGH)
        {
            if (millis() - lastButtonPress > debounceDelay)
            {
                lastButtonPress = millis();

                // Almacenar evento offline
                if (addPendingEvent(lastButtonPress))
                {
                    localContador++;
                    saveLocalContador(localContador);

                    // Feedback visual (parpadeo rápido = offline)
                    for (int i = 0; i < 5; i++)
                    {
                        digitalWrite(LED_PIN, HIGH);
                        delay(50);
                        digitalWrite(LED_PIN, LOW);
                        delay(50);
                    }

                    Serial.print("📦 OFFLINE - Contador local: ");
                    Serial.print(localContador);
                    Serial.print(" [");
                    Serial.print(queueCount);
                    Serial.println(" eventos en cola]");
                }
            }
        }

        lastButtonState = currentButtonState;
        delay(10);
        return;
    }

    // Manejar reset solicitado desde la app
    if (resetRequested)
    {
        resetRequested = false;
        Serial.println("\n>>> RESET SOLICITADO <<<");

        if (Firebase.RTDB.setInt(&fbdo, "/contador", 0))
        {
            Serial.println("✓ Contador reiniciado a 0");
            localContador = 0;
            saveLocalContador(0);

            // Limpiar cola de eventos pendientes
            queueCount = 0;
            queueHead = 0;
            queueTail = 0;

            // Resetear la señal de reset
            Firebase.RTDB.setBool(&fbdo, "/reset", false);

            // Parpadear LED
            for (int i = 0; i < 3; i++)
            {
                digitalWrite(LED_PIN, HIGH);
                delay(100);
                digitalWrite(LED_PIN, LOW);
                delay(100);
            }
        }
        else
        {
            Serial.println("Error al resetear contador:");
            Serial.println(fbdo.errorReason());
        }
    }

    // Leer estado del botón con debounce (modo online)
    currentButtonState = digitalRead(BUTTON_PIN);

    if (currentButtonState == LOW && lastButtonState == HIGH)
    {
        unsigned long currentTime = millis();

        if (currentTime - lastButtonPress > debounceDelay)
        {
            lastButtonPress = currentTime;

            digitalWrite(LED_PIN, HIGH);

            // Incrementar contador local primero
            localContador++;
            int newCount = localContador;

            Serial.print("Producto detectado! Contador: ");
            Serial.println(newCount);

            // Intentar actualizar en Firebase
            if (Firebase.RTDB.setInt(&fbdo, "/contador", newCount))
            {
                Serial.println("✓ Contador actualizado en Firebase");
                saveLocalContador(newCount);
            }
            else
            {
                Serial.println("⚠ Error al actualizar Firebase, almacenando offline");
                Serial.println(fbdo.errorReason());

                // Si falla, agregar a la cola para sincronización posterior
                addPendingEvent(lastButtonPress);
                saveLocalContador(newCount);
            }

            digitalWrite(LED_PIN, LOW);
        }
    }

    lastButtonState = currentButtonState;

    // Mantener el stream activo
    if (!Firebase.RTDB.readStream(&streamFbdo))
    {
        // Solo mostrar error si no es timeout normal
        if (streamFbdo.httpCode() != FIREBASE_ERROR_HTTP_CODE_OK)
        {
            Serial.println("Error en stream:");
            Serial.println(streamFbdo.errorReason());
        }
    }

    delay(10); // Pequeño delay para no saturar el CPU
}
