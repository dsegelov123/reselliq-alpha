import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_ml_kit/google_ml_kit.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../widgets/bounding_box_painter.dart';

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

enum ObjectState { detected, identifying, identified, failed }

class TrackedObject {
  final int id;
  final Rect boundingBox;
  ObjectState state;
  String? resultData;
  double? roi;

  TrackedObject({
    required this.id,
    required this.boundingBox,
    this.state = ObjectState.detected,
    this.resultData,
    this.roi,
  });
}

class _ScannerScreenState extends State<ScannerScreen> {
  CameraController? _controller;
  late ObjectDetector _objectDetector;
  bool _isBusy = false;
  
  final Map<int, TrackedObject> _trackedObjects = {};
  Size? _imageSize;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
    _initializeDetector();
  }

  void _initializeDetector() {
    final options = ObjectDetectorOptions(
      mode: DetectionMode.stream,
      classifyObjects: true,
      multipleObjects: true,
    );
    _objectDetector = ObjectDetector(options: options);
  }

  Future<void> _initializeCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) return;

    _controller = CameraController(
      cameras[0],
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.bgra8888,
    );

    await _controller?.initialize();
    if (!mounted) return;

    _controller?.startImageStream(_processCameraImage);
    setState(() {});
  }

  void _processCameraImage(CameraImage image) async {
    if (_isBusy) return;
    _isBusy = true;

    final inputImage = _inputImageFromCameraImage(image);
    if (inputImage == null) return;

    final objects = await _objectDetector.processImage(inputImage);
    
    _updateTracking(objects, image);

    if (mounted) {
      setState(() {
        _imageSize = Size(image.width.toDouble(), image.height.toDouble());
      });
    }
    _isBusy = false;
  }

  void _updateTracking(List<DetectedObject> detectedObjects, CameraImage image) {
    for (final obj in detectedObjects) {
      final id = obj.trackingId ?? obj.hashCode;
      
      if (!_trackedObjects.containsKey(id)) {
        _trackedObjects[id] = TrackedObject(
          id: id,
          boundingBox: obj.boundingBox,
        );
        _initiateIdentification(id, image);
      } else {
        final tracked = _trackedObjects[id]!;
        _trackedObjects[id] = TrackedObject(
          id: id,
          boundingBox: obj.boundingBox,
          state: tracked.state,
          resultData: tracked.resultData,
          roi: tracked.roi,
        );
      }
    }
  }

  Future<void> _initiateIdentification(int id, CameraImage image) async {
    final tracked = _trackedObjects[id];
    if (tracked == null || tracked.state != ObjectState.detected) return;

    setState(() {
      tracked.state = ObjectState.identifying;
    });

    try {
      final dartImage = _convertCameraImage(image);
      if (dartImage == null) throw Exception("Failed to convert image");

      final crop = img.copyCrop(
        dartImage,
        x: tracked.boundingBox.left.toInt(),
        y: tracked.boundingBox.top.toInt(),
        width: tracked.boundingBox.width.toInt(),
        height: tracked.boundingBox.height.toInt(),
      );

      final jpg = Uint8List.fromList(img.encodeJpg(crop));

      final fileName = 'scan_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await Supabase.instance.client.storage
          .from('scans')
          .uploadBinary(fileName, jpg, fileOptions: const FileOptions(contentType: 'image/jpeg'));

      debugPrint("Uploaded real scan crop: $fileName");

      // Listen for the Edge Function to populate results
      _listenForResult(id, fileName);
      
    } catch (e) {
      debugPrint("Identification Error: $e");
      if (mounted) {
        setState(() {
          _trackedObjects[id]?.state = ObjectState.failed;
        });
      }
    }
  }

  void _listenForResult(int id, String fileName) {
    // 1. Generate the public URL for the uploaded image to help the listener
    final imageUrl = Supabase.instance.client.storage.from('scans').getPublicUrl(fileName);

    // 2. Insert the initial record into scans_log
    Supabase.instance.client.from('scans_log').insert({
      'image_url': imageUrl,
      'status': 'pending',
    }).select().single().then((record) {
      final recordId = record['id'];

      // 3. TRIGGER THE BRAIN DIRECTLY (Reliable & Transparent)
      Supabase.instance.client.functions.invoke(
        'identify-item',
        body: {'record': {'id': recordId, 'image_url': imageUrl}},
      ).then((response) {
         print("AI Brain Response: ${response.status}");
      });

      // 4. Listen for the 'completed' update on this specific scan
      Supabase.instance.client
          .from('scans_log')
          .stream(primaryKey: ['id'])
          .eq('id', recordId)
          .listen((data) {
        if (data.isNotEmpty) {
          final scan = data.first;
          if (scan['status'] == 'completed') {
            if (mounted && _trackedObjects.containsKey(id)) {
              setState(() {
                _trackedObjects[id]!.state = ObjectState.identified;
                _trackedObjects[id]!.resultData = "${scan['brand']} ${scan['pattern_name']}";
                _trackedObjects[id]!.roi = (scan['estimated_value_gbp'] as num).toDouble(); 
              });
            }
          }
        }
      });
    });
  }

  img.Image? _convertCameraImage(CameraImage image) {
    try {
      return img.Image.fromBytes(
        width: image.width,
        height: image.height,
        bytes: image.planes[0].bytes.buffer,
        order: img.ChannelOrder.bgra,
      );
    } catch (e) {
      return null;
    }
  }

  InputImage? _inputImageFromCameraImage(CameraImage image) {
    try {
      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      final inputImageMetadata = InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: InputImageRotation.rotation0deg, 
        format: InputImageFormat.bgra8888,
        bytesPerRow: image.planes[0].bytesPerRow,
      );

      return InputImage.fromBytes(bytes: bytes, metadata: inputImageMetadata);
    } catch (e) {
      return null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _objectDetector.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          CameraPreview(_controller!),
          if (_imageSize != null)
            CustomPaint(
              painter: BoundingBoxPainter(
                trackedObjects: _trackedObjects.values.toList(),
                imageSize: _imageSize!,
                previewSize: MediaQuery.of(context).size,
              ),
            ),
          _buildHUDOverlay(),
        ],
      ),
    );
  }

  Widget _buildHUDOverlay() {
    return Positioned(
      bottom: 40,
      left: 0,
      right: 0,
      child: Column(
        children: [
          _buildScanStatus(),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildMetricCard('TRACKING', _trackedObjects.length.toString()),
              const SizedBox(width: 20),
              _buildMetricCard('PROFITABLE', _trackedObjects.values.where((o) => (o.roi ?? 0) > 30).length.toString()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScanStatus() {
    bool isScanning = _trackedObjects.values.any((o) => o.state == ObjectState.identifying);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: isScanning ? Colors.amber.withOpacity(0.8) : Colors.greenAccent.withOpacity(0.8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isScanning ? 'ANALYZING SHELF...' : 'READY TO SCAN',
        style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12),
      ),
    );
  }

  Widget _buildMetricCard(String label, String value) {
    return Container(
      width: 120,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.6),
        border: Border.all(color: Colors.greenAccent.withOpacity(0.5)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class WriteBuffer {
  final List<int> _bytes = [];
  void putUint8List(List<int> list) => _bytes.addAll(list);
  dynamic done() => _BytesData(_bytes);
}

class _BytesData {
  final List<int> _bytes;
  _BytesData(this._bytes);
  dynamic get buffer => this;
  List<int> asUint8List() => _bytes;
}
