import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../core/api.dart';
import '../core/config.dart';
import '../core/models.dart';
import '../core/store.dart';
import '../ui/icons.dart';
import '../ui/widgets.dart';

const _damascus = LatLng(33.5138, 36.2765);

TileLayer osmLayer() => TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'com.dripsyr.app',
      maxZoom: 19,
    );

/// موقع GPS — بيرجع null مع رسالة إذا ما انسمح
Future<Position?> getGpsPosition() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      showToast('فعّل خدمة الموقع (GPS) من إعدادات الجهاز');
      return null;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      showToast('يرجى السماح بالوصول للموقع أو تحديد موقعك على الخريطة');
      return null;
    }
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)),
    );
  } catch (_) {
    showToast('تعذّر تحديد موقعك، جرّب مرة تانية أو حدّده على الخريطة');
    return null;
  }
}

/// معاينة صغيرة للخريطة داخل صفحة الطلب
class MapPreview extends StatelessWidget {
  final double? lat, lng;
  final VoidCallback onTap;
  const MapPreview({super.key, this.lat, this.lng, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final has = lat != null && lng != null;
    final center = has ? LatLng(lat!, lng!) : _damascus;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 190,
        child: Stack(children: [
          IgnorePointer(
            child: FlutterMap(
              key: ValueKey('${center.latitude},${center.longitude}'),
              options: MapOptions(initialCenter: center, initialZoom: has ? 16.0 : 12.0, interactionOptions: const InteractionOptions(flags: InteractiveFlag.none)),
              children: [
                osmLayer(),
                if (has)
                  MarkerLayer(markers: [
                    Marker(point: center, width: 44, height: 44, alignment: Alignment.topCenter, child: const _Pin()),
                  ]),
              ],
            ),
          ),
          Positioned.fill(child: Material(color: Colors.transparent, child: InkWell(onTap: onTap))),
          Positioned(
            bottom: 8,
            right: 8,
            child: GestureDetector(
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: const Color(0xF2FFFFFF), borderRadius: BorderRadius.circular(99), border: Border.all(color: DripColors.stone200), boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 6)]),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const LIcon(Lu.maximize2, size: 14, color: DripColors.stone800),
                  const SizedBox(width: 5),
                  Text(has ? 'تعديل الموقع على الخريطة' : 'افتح الخريطة وحدد موقعك', style: ts(11, w8, DripColors.stone800)),
                ]),
              ),
            ),
          ),
          const Positioned(bottom: 2, left: 6, child: Text('© OpenStreetMap', style: TextStyle(fontSize: 9, color: DripColors.stone500))),
        ]),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin();
  @override
  Widget build(BuildContext context) => const Icon(Icons.location_on, color: DripColors.brand, size: 44, shadows: [Shadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 2))]);
}

/// خريطة كاملة: بحث عن المكان + GPS + دبوس بنص الشاشة
class MapPickerScreen extends StatefulWidget {
  final double? lat, lng;
  const MapPickerScreen({super.key, this.lat, this.lng});
  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  final map = MapController();
  final q = TextEditingController();
  final focus = FocusNode();
  late LatLng center;
  List<PlaceResult> sug = [];
  String sugTitle = '';
  String status = '';
  bool searching = false;
  int seq = 0;
  Timer? debounce;
  bool picked = false;

  @override
  void initState() {
    super.initState();
    picked = widget.lat != null;
    center = picked ? LatLng(widget.lat!, widget.lng!) : _damascus;
  }

  @override
  void dispose() {
    debounce?.cancel();
    q.dispose();
    focus.dispose();
    super.dispose();
  }

  List<String> _tries(String raw) {
    final fillers = RegExp(r'(^|\s)(جانب|بجانب|قرب|بالقرب من|مقابل|قبال|عند|خلف|ورا|حد|بعد|قبل|طلعة|نزلة|في|شارع)(?=\s|$)');
    final parts = raw.split(fillers).map((s) => s.trim()).where((s) => s.isNotEmpty && !fillers.hasMatch(' $s ')).toList();
    final tries = <String>[raw];
    if (parts.length > 1) tries.addAll(['${parts.last} ${parts.first}', parts.last, parts.first]);
    final words = raw.split(' ');
    if (words.length > 2) tries.add(words.sublist(words.length - 2).join(' '));
    return tries.toSet().take(4).toList();
  }

  Future<void> _run(String raw, {bool autoPick = false}) async {
    final my = ++seq;
    setState(() {
      searching = true;
      status = '';
    });
    List<PlaceResult> results = [];
    try {
      for (final t in _tries(raw)) {
        results = await Api.placeSearch(t);
        if (my != seq) return;
        if (results.isNotEmpty) break;
      }
    } catch (_) {
      if (my == seq) {
        setState(() {
          searching = false;
          sug = [];
          status = 'تعذّر البحث الآن — حرّك الخريطة لتحديد موقعك';
        });
      }
      return;
    }
    if (my != seq) return;
    setState(() {
      searching = false;
      if (results.isEmpty) {
        sug = [];
        status = 'ما لقينا المكان — جرّب اسم المنطقة أو الحي فقط، أو حرّك الخريطة مباشرة';
      } else {
        sugTitle = '';
        sug = results;
      }
    });
    if (autoPick && results.isNotEmpty) _choose(results.first);
  }

  void _onChanged(String v) {
    debounce?.cancel();
    final raw = v.replaceAll(RegExp(r'[<>]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (raw.length < 2) {
      seq++;
      setState(() => sug = []);
      return;
    }
    debounce = Timer(const Duration(milliseconds: 350), () => _run(raw));
  }

  Future<void> _choose(PlaceResult r) async {
    q.text = r.name;
    focus.unfocus();
    final c = LatLng(r.lat, r.lng);
    map.move(c, r.isArea ? 15.0 : 17.0);
    setState(() {
      center = c;
      picked = true;
      sug = [];
      status = 'تم تحديد: ${r.name}${r.sub.isNotEmpty ? ' — ${r.sub}' : ''} · حرّك الخريطة لتضبط المكان الدقيق';
    });
    if (r.isArea) {
      final my = ++seq;
      try {
        final marks = await Api.placeLandmarks(r.lat, r.lng);
        if (my != seq || !mounted) return;
        if (marks.isNotEmpty) {
          setState(() {
            sugTitle = 'أشهر المعالم في ${r.name} — اختر الأقرب لك';
            sug = marks;
          });
        }
      } catch (_) {}
    }
  }

  Future<void> _gps() async {
    showToast('جارٍ تحديد موقعك بدقة...');
    final pos = await getGpsPosition();
    if (pos == null || !mounted) return;
    final c = LatLng(pos.latitude, pos.longitude);
    map.move(c, 17.0);
    setState(() {
      center = c;
      picked = true;
      status = 'تم تحديد موقعك عبر GPS — حرّك الخريطة إذا بدك تضبطه';
    });
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: false,
      body: Stack(children: [
        Positioned.fill(
          child: FlutterMap(
            mapController: map,
            options: MapOptions(
              initialCenter: center,
              initialZoom: picked ? 17.0 : 12.0,
              minZoom: 6,
              maxZoom: 19,
              onPositionChanged: (camera, hasGesture) {
                center = camera.center;
                if (hasGesture && !picked) setState(() => picked = true);
              },
              onTap: (_, p) {
                map.move(p, map.camera.zoom < 15 ? 16.0 : map.camera.zoom);
                setState(() {
                  center = p;
                  picked = true;
                  sug = [];
                });
              },
            ),
            children: [osmLayer()],
          ),
        ),
        // الدبوس بنص الخريطة
        IgnorePointer(
          child: Center(
            child: Padding(padding: const EdgeInsets.only(bottom: 44), child: const _Pin()),
          ),
        ),
        // البحث
        Positioned(
          top: mq.padding.top + 8,
          left: 12,
          right: 12,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              RoundIconButton(Lu.arrowRight, onTap: () => Navigator.pop(context), bg: Colors.white, size: 44, shadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 8)]),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 8)]),
                  child: TextField(
                    controller: q,
                    focusNode: focus,
                    onChanged: _onChanged,
                    onSubmitted: (v) {
                      final raw = v.trim();
                      if (raw.length < 2) return;
                      if (sug.isNotEmpty) {
                        _choose(sug.first);
                      } else {
                        _run(raw, autoPick: true);
                      }
                    },
                    textInputAction: TextInputAction.search,
                    style: ts(14, w7),
                    decoration: fieldDeco('ابحث عن مكانك: مثال صحنايا كازية النصر').copyWith(
                      suffixIcon: searching
                          ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: DripColors.brand)))
                          : const LIcon(Lu.search, size: 18, color: DripColors.stone400),
                    ),
                  ),
                ),
              ),
            ]),
            if (sug.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8),
                constraints: BoxConstraints(maxHeight: mq.size.height * .4),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: DripColors.stone200), boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 10)]),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
                    if (sugTitle.isNotEmpty)
                      Container(color: DripColors.stone50, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), child: Text(sugTitle, style: ts(11, w8, DripColors.brand))),
                    for (final r in sug)
                      InkWell(
                        onTap: () => _choose(r),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Padding(padding: const EdgeInsets.only(top: 2), child: LIcon(r.isArea ? Lu.map : Lu.mapPin, size: 16, color: DripColors.brand)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text.rich(TextSpan(children: [
                                  TextSpan(text: r.name, style: ts(13, w8)),
                                  if (r.label.isNotEmpty) TextSpan(text: ' · ${r.label}', style: ts(10, w7, DripColors.stone400)),
                                ])),
                                if (r.sub.isNotEmpty) Text(r.sub, style: ts(11, w7, DripColors.stone500, 1.4)),
                              ]),
                            ),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ),
          ]),
        ),
        // الأسفل
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 14 + mq.padding.bottom),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 16)],
            ),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(status.isNotEmpty ? status : (picked ? 'حرّك الخريطة لحتى يصير الدبوس على مكانك بالضبط' : 'حرّك الخريطة أو ابحث أو اضغط «موقعي الحالي»'),
                  style: ts(12, w8, picked ? DripColors.emerald700 : DripColors.stone600, 1.5)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: Pill('موقعي الحالي', icon: Lu.crosshair, bg: Colors.white, fg: DripColors.stone800, border: const BorderSide(color: DripColors.stone300), onTap: _gps),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: Pill('تأكيد الموقع', icon: Lu.check, onTap: picked ? () => Navigator.pop(context, center) : null),
                ),
              ]),
              const SizedBox(height: 6),
              Center(child: Text('© OpenStreetMap', style: ts(9, FontWeight.w400, DripColors.stone400))),
            ]),
          ),
        ),
      ]),
    );
  }
}
