import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  int _contador = 0;
  bool _isResetting = false;
  final int _limite = 10; // Límite configurable
  
  // Almacenamiento temporal y conectividad
  bool _isOnline = true;
  late SharedPreferences _prefs;
  final List<Map<String, dynamic>> _pendingCommands = [];
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  StreamSubscription<DatabaseEvent>? _contadorSubscription;

  @override
  void initState() {
    super.initState();
    _initOfflineSupport();
    _listenToContador();
    _monitorConnectivity();
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _contadorSubscription?.cancel();
    super.dispose();
  }

  // ====================================
  // ALMACENAMIENTO TEMPORAL
  // ====================================

  Future<void> _initOfflineSupport() async {
    _prefs = await SharedPreferences.getInstance();
    
    // Cargar contador desde cache local
    final cachedContador = _prefs.getInt('contador_cache') ?? 0;
    setState(() {
      _contador = cachedContador;
    });
    
    // Cargar comandos pendientes
    final pendingJson = _prefs.getStringList('pending_commands') ?? [];
    for (var cmd in pendingJson) {
      try {
        _pendingCommands.add({'command': cmd, 'timestamp': DateTime.now().millisecondsSinceEpoch});
      } catch (e) {
        debugPrint('Error cargando comando pendiente: $e');
      }
    }
    
    if (_pendingCommands.isNotEmpty) {
      debugPrint('📦 ${_pendingCommands.length} comandos pendientes cargados');
    }
  }

  Future<void> _saveCachedContador(int valor) async {
    await _prefs.setInt('contador_cache', valor);
    debugPrint('💾 Contador guardado en cache: $valor');
  }

  Future<void> _addPendingCommand(String command) async {
    _pendingCommands.add({
      'command': command,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    
    final commandStrings = _pendingCommands.map((c) => c['command'] as String).toList();
    await _prefs.setStringList('pending_commands', commandStrings);
    
    debugPrint('📦 Comando agregado a cola: $command [${_pendingCommands.length} pendientes]');
  }

  Future<void> _syncPendingCommands() async {
    if (_pendingCommands.isEmpty) return;
    
    debugPrint('🔄 Sincronizando ${_pendingCommands.length} comandos pendientes...');
    
    final commandsToSync = List<Map<String, dynamic>>.from(_pendingCommands);
    _pendingCommands.clear();
    
    int syncCount = 0;
    for (var cmd in commandsToSync) {
      try {
        if (cmd['command'] == 'reset') {
          await _database.update({'reset': true});
          syncCount++;
          debugPrint('  ✓ Reset sincronizado');
        }
      } catch (e) {
        debugPrint('  ✗ Error sincronizando: $e');
        _pendingCommands.add(cmd); // Reintentar después
      }
      
      await Future.delayed(const Duration(milliseconds: 500));
    }
    
    // Guardar comandos que no se pudieron sincronizar
    if (_pendingCommands.isEmpty) {
      await _prefs.remove('pending_commands');
      debugPrint('✅ Todos los comandos sincronizados');
    } else {
      final commandStrings = _pendingCommands.map((c) => c['command'] as String).toList();
      await _prefs.setStringList('pending_commands', commandStrings);
      debugPrint('⚠ ${_pendingCommands.length} comandos siguen pendientes');
    }
    
    if (mounted && syncCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ $syncCount comando(s) sincronizado(s)'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  // ====================================
  // MONITOREO DE CONECTIVIDAD
  // ====================================

  void _monitorConnectivity() {
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
      (List<ConnectivityResult> results) async {
        final wasOnline = _isOnline;
        final isOnline = results.any((result) => 
          result != ConnectivityResult.none
        );
        
        setState(() {
          _isOnline = isOnline;
        });
        
        // Detectar reconexión
        if (isOnline && !wasOnline) {
          debugPrint('🔄 RECONEXIÓN DETECTADA');
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Row(
                  children: [
                    Icon(Icons.cloud_done, color: Colors.white),
                    SizedBox(width: 12),
                    Text('Conexión restaurada - Sincronizando...'),
                  ],
                ),
                backgroundColor: Colors.blue,
                duration: Duration(seconds: 2),
              ),
            );
          }
          
          // Sincronizar comandos pendientes
          await _syncPendingCommands();
          
          // Actualizar contador desde Firebase
          try {
            final snapshot = await _database.child('contador').get();
            if (snapshot.value != null) {
              final remoteCount = snapshot.value as int;
              setState(() {
                _contador = remoteCount;
              });
              await _saveCachedContador(remoteCount);
              debugPrint('📥 Contador sincronizado desde Firebase: $remoteCount');
            }
          } catch (e) {
            debugPrint('Error sincronizando contador: $e');
          }
        } else if (!isOnline && wasOnline) {
          debugPrint('⚠ CONEXIÓN PERDIDA - Modo offline');
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Row(
                  children: [
                    Icon(Icons.cloud_off, color: Colors.white),
                    SizedBox(width: 12),
                    Text('Sin conexión - Modo offline activado'),
                  ],
                ),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 3),
              ),
            );
          }
        }
      },
    );
  }

  void _listenToContador() {
    _contadorSubscription = _database.child('contador').onValue.listen(
      (event) async {
        if (event.snapshot.value != null) {
          final int nuevoContador = event.snapshot.value as int;
          
          setState(() {
            _contador = nuevoContador;
          });
          
          // Guardar en cache local
          await _saveCachedContador(nuevoContador);

          // Mostrar alerta si alcanza el límite
          if (nuevoContador >= _limite && nuevoContador != 0) {
            _showLimiteAlert();
          }
        }
      },
      onError: (error) {
        debugPrint('Error en Stream: $error');
        setState(() {
          _isOnline = false;
        });
      },
    );
  }

  void _showLimiteAlert() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(
          Icons.warning_amber_rounded,
          color: Colors.orange,
          size: 48,
        ),
        title: const Text('¡Límite Alcanzado!'),
        content: Text(
          'El contador ha alcanzado el límite de $_limite productos.\n\n'
          '¿Deseas reiniciar el contador?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              _resetContador();
            },
            icon: const Icon(Icons.refresh),
            label: const Text('Reiniciar'),
          ),
        ],
      ),
    );
  }

  Future<void> _resetContador() async {
    setState(() => _isResetting = true);

    try {
      if (!_isOnline) {
        // Modo offline: guardar comando para sincronizar después
        await _addPendingCommand('reset');
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.cloud_off, color: Colors.white),
                  const SizedBox(width: 12),
                  Text('📦 Reset guardado (${_pendingCommands.length} pendientes)'),
                ],
              ),
              backgroundColor: Colors.orange,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        }
        return;
      }
      
      // Modo online: enviar inmediatamente
      await _database.update({
        'reset': true,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 12),
                Text('Señal de reset enviada al ESP32'),
              ],
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
      }

      // Esperar un momento para que el ESP32 procese
      await Future.delayed(const Duration(milliseconds: 1500));
    } catch (e) {
      // Si falla el envío, guardar para reintentar
      await _addPendingCommand('reset');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.warning, color: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Error: $e\nComando guardado para reintento'),
                ),
              ],
            ),
            backgroundColor: Colors.orange,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isResetting = false);
      }
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cerrar Sesión'),
        content: const Text('¿Estás seguro que deseas cerrar sesión?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cerrar Sesión'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    }
  }

  Color _getContadorColor() {
    if (_contador >= _limite) return Colors.red;
    if (_contador >= _limite * 0.7) return Colors.orange;
    return Colors.green;
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Cerrar Sesión',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          // Refrescar datos
          final snapshot = await _database.child('contador').get();
          if (snapshot.value != null) {
            setState(() {
              _contador = snapshot.value as int;
            });
          }
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Info del usuario
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.blue,
                        child: Text(
                          user?.email?.substring(0, 1).toUpperCase() ?? 'U',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Usuario conectado',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                            Text(
                              user?.email ?? 'Usuario',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _isOnline ? Colors.green[100] : Colors.orange[100],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.circle,
                              size: 8,
                              color: _isOnline ? Colors.green[700] : Colors.orange[700],
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _isOnline ? 'En línea' : 'Offline',
                              style: TextStyle(
                                fontSize: 12,
                                color: _isOnline ? Colors.green[700] : Colors.orange[700],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (_pendingCommands.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${_pendingCommands.length}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Contador principal
              Card(
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        _getContadorColor(),
                        _getContadorColor().withOpacity(0.7),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.shopping_cart,
                        size: 64,
                        color: Colors.white,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'PRODUCTOS CONTADOS',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$_contador',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 72,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Límite: $_limite',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Progreso
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Progreso',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${(_contador / _limite * 100).clamp(0, 100).toStringAsFixed(0)}%',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _getContadorColor(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: (_contador / _limite).clamp(0.0, 1.0),
                          minHeight: 12,
                          backgroundColor: Colors.grey[200],
                          valueColor: AlwaysStoppedAnimation<Color>(
                            _getContadorColor(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Botón Reset
              FilledButton.icon(
                onPressed: _isResetting ? null : _resetContador,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.red,
                ),
                icon: _isResetting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.refresh),
                label: Text(
                  _isResetting ? 'REINICIANDO...' : 'REINICIAR CONTADOR',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Info
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue[200]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.blue[700]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Presiona el botón en el ESP32 para incrementar el contador',
                        style: TextStyle(
                          color: Colors.blue[900],
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
