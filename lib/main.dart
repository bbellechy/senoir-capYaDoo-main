import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const MyApp());
}

final FlutterLocalNotificationsPlugin _notificationsPlugin =
    FlutterLocalNotificationsPlugin();

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final TextRecognizer _textRecognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );
  final FlutterTts _flutterTts = FlutterTts();
  final TextEditingController _ttsController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  String? _barcodeValue;
  String _recognizedText = '';
  bool _isProcessingText = false;
  bool _isSpeaking = false;
  bool _cameraGranted = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initializeNotifications();
    _requestPermissions();
    _configureTts();
  }

  @override
  void dispose() {
    _scannerController.dispose();
    _textRecognizer.close();
    _ttsController.dispose();
    _flutterTts.stop();
    super.dispose();
  }

  Future<void> _requestPermissions() async {
    final statuses = await [
      Permission.camera,
      Permission.notification,
      if (Platform.isIOS) Permission.photos,
    ].request();

    if (!mounted) return;
    setState(() {
      _cameraGranted = statuses[Permission.camera]?.isGranted ?? false;
    });
  }

  Future<void> _configureTts() async {
    await _flutterTts.setLanguage('th-TH');
    await _flutterTts.setSpeechRate(0.45);
    await _flutterTts.setPitch(1.0);

    _flutterTts.setCompletionHandler(() {
      if (!mounted) return;
      setState(() => _isSpeaking = false);
    });
  }

  Future<void> _initializeNotifications() async {
    const AndroidInitializationSettings androidInitSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initSettings = InitializationSettings(
      android: androidInitSettings,
    );

    await _notificationsPlugin.initialize(initSettings);
  }

  Future<void> _showNotification() async {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
          'default_channel_id',
          'Default Notifications',
          channelDescription: 'Basic notification channel',
          importance: Importance.high,
          priority: Priority.high,
        );

    const NotificationDetails platformDetails = NotificationDetails(
      android: androidDetails,
    );

    await _notificationsPlugin.show(
      0,
      'แจ้งเตือนปกติ',
      'นี่คือข้อความจากการทดสอบ Flutter 🚀',
      platformDetails,
    );
  }

  Future<void> _showBigPictureNotification() async {
    final bigPicture = BigPictureStyleInformation(
      const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
      contentTitle: 'ข่าวด่วน ⚡',
      htmlFormatContentTitle: true,
      summaryText: 'รายละเอียดข่าวพร้อมรูปภาพ',
      htmlFormatSummaryText: true,
    );

    final NotificationDetails platformDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        'image_channel_id',
        'Image Notifications',
        channelDescription: 'Notification with image and text',
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: bigPicture,
      ),
    );

    await _notificationsPlugin.show(
      1,
      'แจ้งเตือนพร้อมรูป',
      'ลองใช้ BigPictureStyle ดูสิครับ 🎨',
      platformDetails,
    );
  }

  void _onBarcodeDetect(BarcodeCapture capture) {
    final first = capture.barcodes.isEmpty ? null : capture.barcodes.first;
    if (first == null) return;
    final value = first.rawValue ?? first.displayValue;
    if (value == null) return;
    if (value == _barcodeValue) return;
    setState(() {
      _barcodeValue = value;
    });
  }

  Future<void> _pickImageAndRecognizeText(ImageSource source) async {
    try {
      setState(() {
        _isProcessingText = true;
        _errorMessage = null;
      });

      final XFile? image = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
      );
      if (image == null) {
        setState(() => _isProcessingText = false);
        return;
      }

      final inputImage = InputImage.fromFilePath(image.path);
      final recognizedText = await _textRecognizer.processImage(inputImage);

      setState(() {
        _recognizedText = recognizedText.text.trim();
        if (_recognizedText.isNotEmpty) {
          _ttsController.text = _recognizedText;
        }
      });
    } catch (e) {
      setState(() => _errorMessage = 'วิเคราะห์ข้อความไม่สำเร็จ: $e');
    } finally {
      setState(() => _isProcessingText = false);
    }
  }

  Future<void> _speakText() async {
    final text = _ttsController.text.trim();
    if (text.isEmpty) return;
    setState(() => _isSpeaking = true);
    await _flutterTts.speak(text);
  }

  Future<void> _stopSpeaking() async {
    await _flutterTts.stop();
    if (!mounted) return;
    setState(() => _isSpeaking = false);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pharma Demo',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: Scaffold(
        appBar: AppBar(title: const Text('ตัวช่วยเภสัช (Demo)')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionCard(
                title: 'ทดลองแจ้งเตือน',
                child: Column(
                  children: [
                    FilledButton(
                      onPressed: _showNotification,
                      child: const Text('แจ้งเตือนข้อความปกติ'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _showBigPictureNotification,
                      child: const Text('แจ้งเตือนแบบมีรูปภาพ'),
                    ),
                  ],
                ),
              ),
              _SectionCard(
                title: 'สแกนบาร์โค้ด (mobile_scanner)',
                child: Column(
                  children: [
                    SizedBox(
                      height: 220,
                      child: _cameraGranted
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: MobileScanner(
                                controller: _scannerController,
                                onDetect: _onBarcodeDetect,
                                fit: BoxFit.cover,
                              ),
                            )
                          : const Center(
                              child: Text('ต้องอนุญาตกล้องก่อนถึงจะสแกนได้'),
                            ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _barcodeValue == null
                          ? 'ยังไม่พบข้อมูลจากบาร์โค้ด'
                          : 'ผลลัพธ์: $_barcodeValue',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async =>
                              _scannerController.switchCamera(),
                          icon: const Icon(Icons.cameraswitch),
                          label: const Text('สลับกล้อง'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async =>
                              _scannerController.toggleTorch(),
                          icon: const Icon(Icons.flash_on),
                          label: const Text('ไฟฉาย'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _SectionCard(
                title: 'อ่านข้อความบนฉลาก (ML Kit)',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: _isProcessingText
                          ? null
                          : () =>
                                _pickImageAndRecognizeText(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera),
                      label: Text(
                        _isProcessingText
                            ? 'กำลังประมวลผล...'
                            : 'ถ่ายรูปฉลากเพื่อตรวจข้อความ',
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _isProcessingText
                          ? null
                          : () =>
                                _pickImageAndRecognizeText(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library),
                      label: const Text('เลือกรูปจากคลังภาพ'),
                    ),
                    const SizedBox(height: 12),
                    if (_errorMessage != null)
                      Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    Text(
                      _recognizedText.isEmpty
                          ? 'ยังไม่มีข้อความที่ถูกถอด'
                          : 'ข้อความที่อ่านได้:\n$_recognizedText',
                    ),
                  ],
                ),
              ),
              _SectionCard(
                title: 'Text-to-Speech (flutter_tts)',
                child: Column(
                  children: [
                    TextField(
                      controller: _ttsController,
                      minLines: 3,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'ข้อความที่อยากให้อ่านออกเสียง',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _isSpeaking ? null : _speakText,
                            icon: const Icon(Icons.volume_up),
                            label: const Text('เริ่มอ่าน'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isSpeaking ? _stopSpeaking : null,
                            icon: const Icon(Icons.stop),
                            label: const Text('หยุด'),
                          ),
                        ),
                      ],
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 20),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}
