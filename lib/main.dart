import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  runApp(const WheelOfNamesApp());
}

class WheelOfNamesApp extends StatelessWidget {
  const WheelOfNamesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wheel of Names',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF2C006C),
        scaffoldBackgroundColor: Colors.black,
        cardTheme: CardThemeData(
          color: const Color(0xFF121212),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 0,
        ),
      ),
      home: const WheelHome(),
    );
  }
}

/* =========================
   MODEL
   ========================= */

class EntryItem {
  String text;
  Color color;
  EntryItem({required this.text, required this.color});
}

/* =========================
   HOME
   ========================= */

class WheelHome extends StatefulWidget {
  const WheelHome({super.key});

  @override
  State<WheelHome> createState() => _WheelHomeState();
}

class _WheelHomeState extends State<WheelHome> with SingleTickerProviderStateMixin {
  final _rnd = Random();
  final _entriesCtrl = TextEditingController();

  late final AnimationController _spinCtrl;
  late Animation<double> _curve;

  double _baseAngle = 0.0;
  double _currentAngle = 0.0;
  double _targetAngle = 0.0;

  bool _spinning = false;

  List<EntryItem> _items = [];
  int? _winnerIndex;
  String _winnerText = "";
  final List<String> _history = [];

  bool _removeWinner = true;
  bool _confetti = true;
  bool _hideCenterText = false;
  int _spinMs = 2600;

  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _entriesCtrl.text = "Emily\nBrian\nWinston\nHanna\nGabriel\nPaul\nEric";
    _syncFromText();

    _spinCtrl = AnimationController(vsync: this, duration: Duration(milliseconds: _spinMs));
    _curve = CurvedAnimation(parent: _spinCtrl, curve: Curves.easeOutCubic);

    _spinCtrl.addListener(_onTick);
    _spinCtrl.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        _spinning = false;
        _baseAngle = _targetAngle;
        _currentAngle = _baseAngle;

        if (_items.isEmpty) {
          setState(() {});
          return;
        }

        final idx = _computeWinnerIndex(_baseAngle);
        _winnerIndex = idx;
        _winnerText = _items[idx].text;

        _history.insert(0, _winnerText);
        if (_history.length > 30) _history.removeLast();

        if (_removeWinner && _items.length > 1) {
          _items.removeAt(idx);
          _rebuildTextFromItems();
          _winnerIndex = null;
        }

        setState(() {});
        _showWinnerDialog(_winnerText);
      }
    });

    _entriesCtrl.addListener(_syncFromText);
  }

  @override
  void dispose() {
    _spinCtrl.dispose();
    _entriesCtrl.dispose();
    super.dispose();
  }

  void _syncFromText() {
    final lines = _entriesCtrl.text
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final old = _items;
    final next = <EntryItem>[];

    for (int i = 0; i < lines.length; i++) {
      final t = lines[i];
      final prevIndex = old.indexWhere((x) => x.text == t);
      if (prevIndex >= 0) {
        next.add(EntryItem(text: t, color: old[prevIndex].color));
      } else {
        next.add(EntryItem(text: t, color: _vibrantColor(i)));
      }
    }

    setState(() {
      _items = next;
      if (_items.isEmpty) {
        _winnerIndex = null;
        _winnerText = "";
      }
    });
  }

  void _rebuildTextFromItems() {
    _entriesCtrl.removeListener(_syncFromText);
    _entriesCtrl.text = _items.map((e) => e.text).join("\n");
    _entriesCtrl.selection = TextSelection.collapsed(offset: _entriesCtrl.text.length);
    _entriesCtrl.addListener(_syncFromText);
  }

  Color _vibrantColor(int index) {
    final hues = [210, 260, 320, 10, 40, 160, 190];
    final h = hues[index % hues.length].toDouble();
    return HSVColor.fromAHSV(1, h, 0.7, 0.9).toColor();
  }

  void _spin() {
    if (_spinning) return;
    if (_items.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Kamida 2 ta entry kiriting.")),
      );
      return;
    }

    setState(() {
      _spinning = true;
      _winnerIndex = null;
      _winnerText = "";
    });

    _spinCtrl.duration = Duration(milliseconds: _spinMs);
    _spinCtrl.reset();
    _curve = CurvedAnimation(parent: _spinCtrl, curve: Curves.easeOutCubic);

    final fullTurns = 6 + _rnd.nextInt(4);
    final extra = _rnd.nextDouble() * 2 * pi;
    final to = _baseAngle + (2 * pi * fullTurns) + extra;

    _targetAngle = to;
    _spinCtrl.forward();
  }

  void _onTick() {
    setState(() => _currentAngle = _baseAngle + (_targetAngle - _baseAngle) * _curve.value);
  }

  int _computeWinnerIndex(double finalAngle) {
    final n = _items.length;
    final slice = (2 * pi) / n;
    final a = _norm(0.0 - finalAngle);
    final local = _norm(a + pi / 2);
    return (local / slice).floor().clamp(0, n - 1);
  }

  double _norm(double a) => (a % (2 * pi) + 2 * pi) % (2 * pi);

  void _shuffle() {
    if (_spinning) return;
    _items.shuffle(_rnd);
    _rebuildTextFromItems();
    setState(() {});
  }

  void _sortAZ() {
    if (_spinning) return;
    _items.sort((a, b) => a.text.toLowerCase().compareTo(b.text.toLowerCase()));
    _rebuildTextFromItems();
    setState(() {});
  }

  void _clearAll() {
    if (_spinning) return;
    setState(() {
      _items.clear();
      _entriesCtrl.clear();
      _winnerIndex = null;
      _winnerText = "";
      _history.clear();
      _baseAngle = 0; _currentAngle = 0; _targetAngle = 0;
    });
  }

  void _removeAt(int i) {
    if (_spinning) return;
    _items.removeAt(i);
    _rebuildTextFromItems();
    setState(() {});
  }

  void _editColor(int index) async {
    final picked = await showModalBottomSheet<Color>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ColorPickerSheet(initial: _items[index].color),
    );
    if (picked != null) setState(() => _items[index].color = picked);
  }

  void _showWinnerDialog(String t) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Text("G'olib!", style: TextStyle(color: Colors.white)),
        content: Text(t, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.blueAccent)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("OK")),
        ],
      ),
    );
  }

  void _openAdvanced() async {
    final res = await showDialog<_AdvancedResult>(
      context: context,
      builder: (_) => _AdvancedDialog(
        removeWinner: _removeWinner,
        confetti: _confetti,
        spinMs: _spinMs,
        hideCenterText: _hideCenterText,
      ),
    );
    if (res != null) {
      setState(() {
        _removeWinner = res.removeWinner;
        _confetti = res.confetti;
        _spinMs = res.spinMs;
        _hideCenterText = res.hideCenterText;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: Colors.black,
        surfaceTintColor: Colors.transparent,
        title: const Text("Wheel of Names", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        actions: [
          IconButton(onPressed: _openAdvanced, icon: const Icon(Icons.tune, color: Colors.white70)),
          IconButton(onPressed: _clearAll, icon: const Icon(Icons.delete_sweep_outlined, color: Colors.redAccent)),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            if (c.maxWidth >= 900) {
              return Row(
                children: [
                  Expanded(flex: 3, child: _wheelPane(cs)),
                  const VerticalDivider(width: 1, color: Colors.white10),
                  SizedBox(width: 400, child: _rightPane(cs)),
                ],
              );
            }
            return Column(
              children: [
                Expanded(flex: 4, child: _wheelPane(cs)),
                Expanded(flex: 6, child: _rightPane(cs)),
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _spin,
        backgroundColor: cs.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.play_arrow_rounded, size: 30),
        label: Text(_spinning ? "Aylanmoqda..." : "AYLANTIRISH", style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _wheelPane(ColorScheme cs) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                painter: _WheelPainter(items: _items, rotation: _spinning ? _currentAngle : _baseAngle, highlightIndex: _winnerIndex),
                child: const SizedBox.expand(),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: _SidePointer(color: cs.primary),
                ),
              ),
              if (!_hideCenterText)
                Container(
                  width: 80, height: 80,
                  decoration: const BoxDecoration(color: Colors.black, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 10)]),
                  child: Center(child: Text(_spinning ? "..." : "GO", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
                ),
              if (_confetti && !_spinning && _winnerText.isNotEmpty)
                IgnorePointer(child: CustomPaint(painter: _ConfettiPainter(seed: _winnerText.hashCode), child: const SizedBox.expand())),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rightPane(ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          SegmentedButton<int>(
            style: SegmentedButton.styleFrom(backgroundColor: const Color(0xFF121212), selectedBackgroundColor: cs.primary),
            segments: const [
              ButtonSegment(value: 0, icon: Icon(Icons.edit_note), label: Text("Ismlar")),
              ButtonSegment(value: 1, icon: Icon(Icons.history), label: Text("Tarix")),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
          const SizedBox(height: 12),
          Expanded(child: _tab == 0 ? _entriesCard(cs) : _resultsCard(cs)),
          const SizedBox(height: 80), // FAB uchun joy
        ],
      ),
    );
  }

  Widget _entriesCard(ColorScheme cs) {
    return Column(
      children: [
        Expanded(
          flex: 2,
          child: TextField(
            controller: _entriesCtrl,
            maxLines: null,
            expands: true,
            style: const TextStyle(color: Colors.white70),
            decoration: InputDecoration(
              hintText: "Ismlarni kiriting...",
              filled: true,
              fillColor: const Color(0xFF1A1A1A),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: OutlinedButton.icon(onPressed: _shuffle, icon: const Icon(Icons.shuffle), label: const Text("Aralashtirish"))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton.icon(onPressed: _sortAZ, icon: const Icon(Icons.sort_by_alpha), label: const Text("Saralash"))),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          flex: 1,
          child: Container(
            decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(15)),
            child: ListView.builder(
              itemCount: _items.length,
              itemBuilder: (_, i) => ListTile(
                dense: true,
                leading: CircleAvatar(backgroundColor: _items[i].color, radius: 8),
                title: Text(_items[i].text, style: const TextStyle(fontSize: 14)),
                trailing: IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => _removeAt(i)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _resultsCard(ColorScheme cs) {
    return Container(
      decoration: BoxDecoration(color: const Color(0xFF1A1A1A), borderRadius: BorderRadius.circular(15)),
      child: Column(
        children: [
          ListTile(
            title: const Text("G'oliblar tarixi", style: TextStyle(fontWeight: FontWeight.bold)),
            trailing: TextButton(onPressed: () => setState(() => _history.clear()), child: const Text("Tozalash")),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: _history.length,
              separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white10),
              itemBuilder: (_, i) => ListTile(
                leading: Text("#${i + 1}", style: const TextStyle(color: Colors.white38)),
                title: Text(_history[i]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/* =========================
   PAINTERS
   ========================= */

class _WheelPainter extends CustomPainter {
  final List<EntryItem> items;
  final double rotation;
  final int? highlightIndex;
  _WheelPainter({required this.items, required this.rotation, this.highlightIndex});

  @override
  void paint(Canvas canvas, Size size) {
    final n = items.length;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2.1;
    if (n == 0) return;

    final slice = 2 * pi / n;
    for (int i = 0; i < n; i++) {
      final angle = rotation + i * slice - pi / 2;
      final paint = Paint()..color = items[i].color;

      canvas.drawPath(Path()..moveTo(center.dx, center.dy)..arcTo(Rect.fromCircle(center: center, radius: radius), angle, slice, false)..close(), paint);

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle + slice / 2);
      final tp = TextPainter(
        text: TextSpan(text: items[i].text, style: TextStyle(color: items[i].color.computeLuminance() > 0.5 ? Colors.black : Colors.white, fontWeight: FontWeight.bold, fontSize: n > 10 ? 10 : 14)),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: radius * 0.8);
      tp.paint(canvas, Offset(radius * 0.4, -tp.height / 2));
      canvas.restore();
    }
  }
  @override
  bool shouldRepaint(_WheelPainter old) => true;
}

class _SidePointer extends StatelessWidget {
  final Color color;
  const _SidePointer({required this.color});
  @override
  Widget build(BuildContext context) {
    return Icon(Icons.arrow_left, size: 50, color: color);
  }
}

class _ConfettiPainter extends CustomPainter {
  final int seed;
  _ConfettiPainter({required this.seed});
  @override
  void paint(Canvas canvas, Size size) {
    final r = Random(seed);
    for (int i = 0; i < 50; i++) {
      final paint = Paint()..color = Color.fromARGB(255, r.nextInt(255), r.nextInt(255), r.nextInt(255));
      canvas.drawCircle(Offset(r.nextDouble() * size.width, r.nextDouble() * size.height), r.nextDouble() * 5, paint);
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/* =========================
   SETTINGS & HELPERS
   ========================= */

class _AdvancedResult {
  final bool removeWinner, confetti, hideCenterText;
  final int spinMs;
  _AdvancedResult({required this.removeWinner, required this.confetti, required this.spinMs, required this.hideCenterText});
}

class _AdvancedDialog extends StatefulWidget {
  final bool removeWinner, confetti, hideCenterText;
  final int spinMs;
  const _AdvancedDialog({required this.removeWinner, required this.confetti, required this.spinMs, required this.hideCenterText});
  @override
  State<_AdvancedDialog> createState() => _AdvancedDialogState();
}

class _AdvancedDialogState extends State<_AdvancedDialog> {
  late bool rw, cf, hc; late int ms;
  @override
  void initState() { super.initState(); rw = widget.removeWinner; cf = widget.confetti; hc = widget.hideCenterText; ms = widget.spinMs; }
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Sozlamalar"),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchListTile(title: const Text("G'olibni o'chirish"), value: rw, onChanged: (v) => setState(() => rw = v)),
          SwitchListTile(title: const Text("Konfetti"), value: cf, onChanged: (v) => setState(() => cf = v)),
          SwitchListTile(title: const Text("Markaziy matnni yashirish"), value: hc, onChanged: (v) => setState(() => hc = v)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Bekor qilish")),
        FilledButton(onPressed: () => Navigator.pop(context, _AdvancedResult(removeWinner: rw, confetti: cf, spinMs: ms, hideCenterText: hc)), child: const Text("Saqlash")),
      ],
    );
  }
}

class _ColorPickerSheet extends StatelessWidget {
  final Color initial;
  const _ColorPickerSheet({required this.initial});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(color: Color(0xFF1E1E1E), borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text("Rangni tanlang", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          Wrap(
            spacing: 15, runSpacing: 15,
            children: [Colors.red, Colors.blue, Colors.green, Colors.yellow, Colors.purple, Colors.orange, Colors.cyan, Colors.pink]
                .map((c) => GestureDetector(onTap: () => Navigator.pop(context, c), child: CircleAvatar(backgroundColor: c, radius: 25))).toList(),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}