import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:image/image.dart' as img;

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Thermal Test',
    theme: ThemeData(
      colorSchemeSeed: const Color(0xFFB18BE8), // พาสเทลม่วงลาเวนเดอร์
      useMaterial3: true,
    ),
    home: const ThermalHome(),
  );
}

class ThermalHome extends StatefulWidget {
  const ThermalHome({super.key});
  @override
  State<ThermalHome> createState() => _ThermalHomeState();
}

class _ThermalHomeState extends State<ThermalHome> {
  List<BluetoothInfo> devices = [];
  String? selectedMac;
  bool connected = false;
  String log = '';

  void addLog(String s) => setState(() => log = '$log\n$s');

  /// ดึงรายชื่ออุปกรณ์ที่ "จับคู่ไว้แล้ว"
 Future<void> loadPaired() async {
  try {
    if (!Platform.isAndroid) {
      addLog('รองรับ Android เท่านั้นน้า');
      return;
    }
    final list = await PrintBluetoothThermal.pairedBluetooths;
    setState(() => devices = list);
    addLog('พบอุปกรณ์ที่จับคู่: ${list.length} ตัว');
  } catch (e) {
    addLog('โหลดรายการไม่สำเร็จ: $e');
  }
}

  /// เชื่อมต่อไปยังพรินเตอร์ที่เลือก
  Future<void> connect() async {
    if (selectedMac == null) {
      addLog('ยังไม่ได้เลือกอุปกรณ์');
      return;
    }
    final ok = await PrintBluetoothThermal.connect(
      macPrinterAddress: selectedMac!,
    );
    setState(() => connected = ok);
    addLog(ok ? 'เชื่อมต่อสำเร็จ' : 'เชื่อมต่อล้มเหลว');
  }

  /// สั่งพิมพ์ตัวอย่าง (ESC/POS)


Future<void> printTest() async {
  if (!await PrintBluetoothThermal.connectionStatus) return;

  final profile = await CapabilityProfile.load();
  final gen = Generator(PaperSize.mm80, profile);

  // ความกว้างงานพิมพ์ของ 80 มม. ส่วนมาก ~576px
  const int w = 576;
  const int h = 400;

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final bg = Paint()..color = const Color(0xFFFFFFFF);
  canvas.drawRect(ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), bg);

  double y = 12.0;

  y += _drawLine(canvas, 'MyDent - Thermal Test',
      maxWidth: w, y: y, size: 28.0, bold: true, center: true);
  y += 8.0;

  y += _drawLine(canvas, 'รายการ', maxWidth: w, y: y, size: 22.0, bold: true);
  y += 6.0;
  y += _drawLine(canvas, 'Tooth Paste     x1        120.00',
      maxWidth: w, y: y, size: 22.0);
  y += 10.0;

  y += _drawLine(canvas, '----------------------------------------',
      maxWidth: w, y: y, size: 20.0, center: true);
  y += 6.0;

  y += _drawLine(canvas, 'ขอบคุณค่ะ',
      maxWidth: w, y: y, size: 24.0, center: true);

  final picture = recorder.endRecording();
  final ui.Image flutterImg = await picture.toImage(w, y.ceil() + 20);
  final byteData =
      await flutterImg.toByteData(format: ui.ImageByteFormat.png);
  final pngBytes = byteData!.buffer.asUint8List();
  final img.Image raster = img.decodePng(pngBytes)!;

  List<int> bytes = [];
  // ลบ highDensity ออก ใช้ค่าเริ่มต้นพอค่ะ
  bytes += gen.imageRaster(raster, align: PosAlign.center);
  bytes += gen.feed(3);


// ตัดกระดาษ (ลอง full ก่อน ถ้าไม่ตัดค่อยสลับเป็น partial)
bytes += gen.cut(mode: PosCutMode.full);

// ปิดท้ายอีกนิด (บางรุ่นชอบมีระยะเผื่อ)
bytes += gen.feed(3);

  await PrintBluetoothThermal.writeBytes(bytes);
}

double _drawLine(ui.Canvas canvas, String text,
    {required int maxWidth,
    required double y,
    double size = 22.0,
    bool bold = false,
    bool center = false}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: size,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
        color: const Color(0xFF000000),
      ),
    ),
    textAlign: center ? TextAlign.center : TextAlign.left,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth.toDouble());

  final dx = center ? (maxWidth - tp.width) / 2 : 0.0;
  tp.paint(canvas, ui.Offset(dx, y));
  return tp.height;
}



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Thermal BT Demo (Pastel)')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: loadPaired,
                  child: const Text('สแกน (Paired)'),
                ),
                FilledButton(
                  onPressed: connected ? null : connect,
                  child: Text(connected ? 'เชื่อมต่อแล้ว' : 'เชื่อมต่อ'),
                ),
                FilledButton(
                  onPressed: connected ? printTest : null,
                  child: const Text('พิมพ์ทดสอบ'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: devices.length,
                itemBuilder: (_, i) {
                  final d = devices[i];
                  final selected = d.macAdress == selectedMac;
                  return ListTile(
                    title: Text(d.name),
                    subtitle: Text(d.macAdress),
                    trailing: selected ? const Icon(Icons.check_circle) : null,
                    onTap: () => setState(() => selectedMac = d.macAdress),
                  );
                },
              ),
            ),
            const Divider(),
            Expanded(
              child: SingleChildScrollView(
                child: Text(log, style: const TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
