import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:paquexpress_app/services/api_service.dart';
import 'package:paquexpress_app/services/camera_service.dart';
import 'package:paquexpress_app/services/location_service.dart';

class ManualDeliveryScreen extends StatefulWidget {
  final int userId;

  const ManualDeliveryScreen({super.key, required this.userId});

  @override
  _ManualDeliveryScreenState createState() => _ManualDeliveryScreenState();
}

class _ManualDeliveryScreenState extends State<ManualDeliveryScreen> {
  final ApiService _apiService = ApiService();
  final TextEditingController _packageIdController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _uniqueIdController = TextEditingController();

  Uint8List? _imageBytes;
  Position? _currentPosition;
  bool _isLoading = false;
  bool _locationLoaded = false;
  String _locationError = '';

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
    _generateUniqueId();
  }

  void _generateUniqueId() {
    final now = DateTime.now();
    final uniqueId = 'MANUAL-${now.millisecondsSinceEpoch}';
    _uniqueIdController.text = uniqueId;
  }

  Future<void> _getCurrentLocation() async {
    try {
      setState(() {
        _locationLoaded = false;
        _locationError = '';
      });

      Position? position = await LocationService.getCurrentLocation();

      if (position != null && mounted) {
        setState(() {
          _currentPosition = position;
          _locationLoaded = true;
        });
      } else {
        setState(() {
          _locationError = 'No se pudo obtener la ubicación';
          _locationLoaded = true;
        });
      }
    } catch (e) {
      print('❌ Error obteniendo ubicación: $e');
      if (mounted) {
        setState(() {
          _locationError = 'Error: $e';
          _locationLoaded = true;
        });
      }
    }
  }

  Future<void> _takePicture() async {
    try {
      setState(() {
        _isLoading = true;
      });

      final imageBytes = await CameraService.takePicture();

      if (imageBytes != null && mounted) {
        setState(() {
          _imageBytes = imageBytes;
          _isLoading = false;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto seleccionada exitosamente'),
            backgroundColor: Color(0xFF4CAF50),
          ),
        );
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      print('❌ Error tomando foto: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _retakePicture() {
    setState(() {
      _imageBytes = null;
    });
  }

  Future<void> _submitManualDelivery() async {
    if (_packageIdController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor ingresa el ID del paquete'),
          backgroundColor: Color(0xFFFF9800),
        ),
      );
      return;
    }

    if (_imageBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor selecciona una foto como evidencia'),
          backgroundColor: Color(0xFFFF9800),
        ),
      );
      return;
    }

    if (_currentPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo obtener la ubicación actual'),
          backgroundColor: Color(0xFFFF9800),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final base64Image = base64Encode(_imageBytes!);
      final packageId = int.tryParse(_packageIdController.text);

      if (packageId == null) {
        throw Exception('ID de paquete inválido');
      }

      final result = await _apiService.registerDelivery(
        packageId: packageId,
        agentId: widget.userId,
        photoEvidence: base64Image,
        latitude: _currentPosition!.latitude,
        longitude: _currentPosition!.longitude,
      );

      if (result['success']) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Entrega registrada exitosamente!'),
            backgroundColor: Color(0xFF4CAF50),
          ),
        );
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${result['message']}'),
            backgroundColor: Color(0xFFF44336),
          ),
        );
      }
    } catch (e) {
      print('❌ Error registrando entrega: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al registrar entrega: $e'),
          backgroundColor: Color(0xFFF44336),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildImagePreview() {
    if (_isLoading) {
      return Container(
        height: 150,
        decoration: BoxDecoration(
          color: Color(0xFFF5F5F5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                color: Color(0xFF4361EE),
              ),
              SizedBox(height: 10),
              Text(
                'Procesando imagen...',
                style: TextStyle(color: Color(0xFF757575)),
              ),
            ],
          ),
        ),
      );
    } else if (_imageBytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            Image.memory(
              _imageBytes!,
              height: 150,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Color(0xFF4CAF50),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: Icon(Icons.check, color: Colors.white, size: 18),
              ),
            ),
          ],
        ),
      );
    } else {
      return Container(
        height: 150,
        decoration: BoxDecoration(
          color: Color(0xFFF5F5F5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Color(0xFFE0E0E0), width: 2),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.photo_camera,
                size: 40,
                color: Color(0xFF9E9E9E),
              ),
              SizedBox(height: 10),
              Text(
                'Presiona para tomar foto',
                style: TextStyle(
                  color: Color(0xFF757575),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  Widget _buildLocationInfo() {
    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _currentPosition != null ? Color(0xFFE8F5E9) : Color(0xFFF5F5F5),
        border: Border.all(
          color:
              _currentPosition != null ? Color(0xFF4CAF50) : Color(0xFFE0E0E0),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.location_on,
            color: _currentPosition != null
                ? Color(0xFF4CAF50)
                : Color(0xFF4361EE),
            size: 28,
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_currentPosition != null) ...[
                  Text(
                    'Lat: ${_currentPosition!.latitude.toStringAsFixed(6)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF212121),
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Lon: ${_currentPosition!.longitude.toStringAsFixed(6)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF212121),
                    ),
                  ),
                ] else if (_locationError.isNotEmpty)
                  Text(
                    _locationError,
                    style: TextStyle(color: Color(0xFFF44336)),
                  )
                else
                  Text(
                    'Obteniendo ubicación...',
                    style: TextStyle(color: Color(0xFF9E9E9E)),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.refresh,
              color: Color(0xFF4361EE),
            ),
            onPressed: _getCurrentLocation,
            tooltip: 'Actualizar ubicación',
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Nueva Entrega Manual'),
        backgroundColor: Color(0xFF4361EE),
        foregroundColor: Colors.white,
        elevation: 4,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(20),
          ),
        ),
      ),
      backgroundColor: Color(0xFFF8F9FA),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Formulario para ID del paquete
            Card(
              color: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Color(0xFFE3F2FD),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.inventory_2, // Cambiado a caja
                            color: Color(0xFF4361EE),
                            size: 24,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Información del Paquete',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF212121),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 20),
                    TextField(
                      controller: _packageIdController,
                      decoration: InputDecoration(
                        labelText: 'ID del Paquete *',
                        labelStyle: TextStyle(color: Color(0xFF757575)),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Color(0xFFE0E0E0)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Color(0xFFE0E0E0)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              BorderSide(color: Color(0xFF4361EE), width: 2),
                        ),
                        hintText: 'Ej: 1, 2, 3...',
                        prefixIcon:
                            Icon(Icons.numbers, color: Color(0xFF4361EE)),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    SizedBox(height: 16),
                    TextField(
                      controller: _addressController,
                      decoration: InputDecoration(
                        labelText: 'Dirección (Opcional)',
                        labelStyle: TextStyle(color: Color(0xFF757575)),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Color(0xFFE0E0E0)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Color(0xFFE0E0E0)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              BorderSide(color: Color(0xFF4361EE), width: 2),
                        ),
                        hintText: 'Dirección de entrega',
                        prefixIcon:
                            Icon(Icons.location_on, color: Color(0xFF4361EE)),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),
                    SizedBox(height: 16),
                    TextField(
                      controller: _uniqueIdController,
                      decoration: InputDecoration(
                        labelText: 'ID Único de Referencia',
                        labelStyle: TextStyle(color: Color(0xFF757575)),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Color(0xFFE0E0E0)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Color(0xFFE0E0E0)),
                        ),
                        prefixIcon:
                            Icon(Icons.qr_code, color: Color(0xFF4361EE)),
                        filled: true,
                        fillColor: Color(0xFFF5F5F5),
                      ),
                      readOnly: true,
                    ),
                  ],
                ),
              ),
            ),

            SizedBox(height: 20),

            // Cámara para evidencia
            Card(
              color: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Color(0xFFFFF8E1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.photo_camera,
                            color: Color(0xFFFF9800),
                            size: 24,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Evidencia Fotográfica *',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF212121),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Toma una foto como evidencia de la entrega:',
                      style: TextStyle(color: Color(0xFF757575)),
                    ),
                    SizedBox(height: 12),
                    GestureDetector(
                      onTap: _takePicture,
                      child: _buildImagePreview(),
                    ),
                    SizedBox(height: 16),
                    if (_imageBytes != null)
                      OutlinedButton.icon(
                        onPressed: _retakePicture,
                        icon: Icon(Icons.refresh, size: 22),
                        label: Text(
                          'VOLVER A TOMAR',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: Size(double.infinity, 50),
                          side: BorderSide(color: Color(0xFF4361EE), width: 2),
                          foregroundColor: Color(0xFF4361EE),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            SizedBox(height: 20),

            // Información de ubicación
            Card(
              color: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.location_on,
                            color: Color(0xFF4CAF50),
                            size: 24,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Ubicación Actual *',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF212121),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Tu ubicación actual se registrará automáticamente:',
                      style: TextStyle(color: Color(0xFF757575)),
                    ),
                    SizedBox(height: 12),
                    _buildLocationInfo(),
                  ],
                ),
              ),
            ),

            SizedBox(height: 30),

            // Botón de entrega
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: (_isLoading ||
                        _imageBytes == null ||
                        _currentPosition == null ||
                        _packageIdController.text.isEmpty)
                    ? null
                    : _submitManualDelivery,
                style: ElevatedButton.styleFrom(
                  backgroundColor: (_imageBytes != null &&
                          _currentPosition != null &&
                          _packageIdController.text.isNotEmpty)
                      ? Color(0xFF4CAF50)
                      : Color(0xFFBDBDBD),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                ),
                child: _isLoading
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                          SizedBox(width: 12),
                          Text('REGISTRANDO...'),
                        ],
                      )
                    : Text(
                        'REGISTRAR ENTREGA',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),

            SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _packageIdController.dispose();
    _addressController.dispose();
    _uniqueIdController.dispose();
    super.dispose();
  }
}
