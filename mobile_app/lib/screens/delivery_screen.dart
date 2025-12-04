import 'dart:convert';
import 'dart:typed_data';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:paquexpress_app/models/package.dart';
import 'package:paquexpress_app/services/api_service.dart';
import 'package:paquexpress_app/services/camera_service.dart';
import 'package:paquexpress_app/services/location_service.dart';
import 'package:paquexpress_app/screens/manual_delivery_screen.dart';
import 'package:paquexpress_app/screens/map_screen.dart';

class DeliveryScreen extends StatefulWidget {
  final Package package;
  final int userId;

  const DeliveryScreen(
      {super.key, required this.package, required this.userId});

  @override
  _DeliveryScreenState createState() => _DeliveryScreenState();
}

class _DeliveryScreenState extends State<DeliveryScreen> {
  final ApiService _apiService = ApiService();
  Uint8List? _imageBytes;
  Position? _currentPosition;
  bool _isLoading = false;
  bool _locationLoaded = false;
  String _locationError = '';

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
  }

  void _createManualDelivery() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ManualDeliveryScreen(userId: widget.userId),
      ),
    );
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al obtener ubicación: $e'),
            backgroundColor: Color(0xFFF44336),
          ),
        );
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se seleccionó ninguna foto'),
            backgroundColor: Color(0xFFFF9800),
          ),
        );
      }
    } catch (e) {
      print('❌ Error tomando foto: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al tomar foto: $e'),
            backgroundColor: Color(0xFFF44336),
          ),
        );
      }
    }
  }

  void _retakePicture() {
    setState(() {
      _imageBytes = null;
    });
  }

  Future<void> _submitDelivery() async {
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

      final result = await _apiService.registerDelivery(
        packageId: widget.package.id,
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

  Widget _buildLocationInfo() {
    return Container(
      height: 150,
      decoration: BoxDecoration(
        color: _currentPosition != null ? Color(0xFFE8F5E9) : Color(0xFFF5F5F5),
        border: Border.all(
          color:
              _currentPosition != null ? Color(0xFF4CAF50) : Color(0xFFE0E0E0),
          width: 2,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.location_on,
              size: 40,
              color: _currentPosition != null
                  ? Color(0xFF4CAF50)
                  : Color(0xFF4361EE),
            ),
            SizedBox(height: 10),
            if (_currentPosition != null) ...[
              Text(
                'Latitud: ${_currentPosition!.latitude.toStringAsFixed(6)}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF212121),
                ),
              ),
              Text(
                'Longitud: ${_currentPosition!.longitude.toStringAsFixed(6)}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF212121),
                ),
              ),
              SizedBox(height: 5),
              if (_currentPosition!.accuracy != null)
                Text(
                  'Precisión: ±${_currentPosition!.accuracy!.toStringAsFixed(2)} metros',
                  style: TextStyle(fontSize: 12, color: Color(0xFF757575)),
                ),
            ] else if (_locationError.isNotEmpty)
              Text(
                _locationError,
                style: TextStyle(color: Color(0xFFF44336)),
                textAlign: TextAlign.center,
              )
            else
              Text(
                'Ubicación no disponible',
                style: TextStyle(color: Color(0xFF9E9E9E)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePreview() {
    if (_isLoading) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: Color(0xFFF5F5F5),
          borderRadius: BorderRadius.circular(16),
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
      return Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.memory(
              _imageBytes!,
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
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
      );
    } else {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: Color(0xFFF5F5F5),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Color(0xFFE0E0E0), width: 2),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.photo_camera,
                size: 50,
                color: Color(0xFF9E9E9E),
              ),
              SizedBox(height: 10),
              Text(
                'Presiona "SELECCIONAR FOTO"',
                style: TextStyle(
                  color: Color(0xFF757575),
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'para elegir una imagen de tu dispositivo',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF9E9E9E),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Entrega: ${widget.package.idUnico}'),
        backgroundColor: Color(0xFF4361EE),
        foregroundColor: Colors.white,
        elevation: 4,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(20),
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.add, size: 24, color: Colors.white),
            onPressed: _createManualDelivery,
            tooltip: 'Nueva entrega manual',
          ),
        ],
      ),
      backgroundColor: Color(0xFFF8F9FA),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Información del paquete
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
                            Icons.inventory_2,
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
                    SizedBox(height: 16),
                    _buildInfoRow('ID del Paquete', widget.package.idUnico),
                    SizedBox(height: 12),
                    _buildInfoRow('Dirección', widget.package.direccion),
                    SizedBox(height: 12),
                    _buildInfoRow('Estado', widget.package.estado),
                    SizedBox(height: 16),
                    _buildLocationInfo(),
                    SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => MapScreen(
                              latitude: widget.package.latitud,
                              longitude: widget.package.longitud,
                              address: widget.package.direccion,
                            ),
                          ),
                        );
                      },
                      icon: Icon(Icons.map, size: 20),
                      label: Text('VER EN MAPA'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF4361EE),
                        foregroundColor: Colors.white,
                        padding:
                            EdgeInsets.symmetric(vertical: 12, horizontal: 20),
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
                          'Evidencia Fotográfica',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF212121),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Toma una foto como evidencia de la entrega:',
                      style: TextStyle(
                        color: Color(0xFF757575),
                      ),
                    ),
                    SizedBox(height: 16),
                    _buildImagePreview(),
                    SizedBox(height: 16),
                    Row(
                      children: [
                        if (_imageBytes == null)
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _isLoading ? null : _takePicture,
                              icon: Icon(Icons.camera_alt, size: 22),
                              label: Text(
                                _isLoading
                                    ? 'PROCESANDO...'
                                    : 'SELECCIONAR FOTO',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Color(0xFF4361EE),
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 2,
                              ),
                            ),
                          )
                        else
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _retakePicture,
                              icon: Icon(Icons.refresh, size: 22),
                              label: Text(
                                'VOLVER A TOMAR',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                side: BorderSide(
                                    color: Color(0xFF4361EE), width: 2),
                                foregroundColor: Color(0xFF4361EE),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                      ],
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
                          'Ubicación Actual',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF212121),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Tu ubicación actual se registrará automáticamente:',
                      style: TextStyle(color: Color(0xFF757575)),
                    ),
                    SizedBox(height: 16),
                    if (!_locationLoaded)
                      Container(
                        height: 150,
                        decoration: BoxDecoration(
                          color: Color(0xFFF5F5F5),
                          borderRadius: BorderRadius.circular(16),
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
                                'Obteniendo ubicación...',
                                style: TextStyle(color: Color(0xFF757575)),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      _buildLocationInfo(),
                    SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _getCurrentLocation,
                      icon: Icon(Icons.refresh, size: 20),
                      label: Text(
                        'ACTUALIZAR UBICACIÓN',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF4CAF50),
                        foregroundColor: Colors.white,
                        padding:
                            EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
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
                        _currentPosition == null)
                    ? null
                    : _submitDelivery,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      (_imageBytes != null && _currentPosition != null)
                          ? Color(0xFF4CAF50)
                          : Color(0xFFBDBDBD),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                  shadowColor: Color(0xFF4CAF50).withOpacity(0.3),
                ),
                child: _isLoading
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          SizedBox(width: 12),
                          Text(
                            'REGISTRANDO ENTREGA...',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        'CONFIRMAR ENTREGA',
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

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 120,
          child: Text(
            '$label:',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF757575),
            ),
          ),
        ),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: Color(0xFF212121),
            ),
          ),
        ),
      ],
    );
  }
}
