import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const ColorPopApp());

const _pink = Color(0xFFEC4899);
const _ink = Color(0xFF1F1235);

class ColorPopApp extends StatelessWidget {
  const ColorPopApp({super.key, this.skipSplash = false, this.random});
  final bool skipSplash;
  final Random? random;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ColorPop',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: _pink),
        scaffoldBackgroundColor: const Color(0xFFFFF7FB),
      ),
      home: skipSplash ? HomeShell(random: random) : const SplashScreen(),
    );
  }
}

// ---------------------------------------------------------------- Splash

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, a, _) =>
            FadeTransition(opacity: a, child: const HomeShell()),
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    const dots = [
      Color(0xFFEC4899),
      Color(0xFFF59E0B),
      Color(0xFF10B981),
      Color(0xFF3B82F6),
      Color(0xFF8B5CF6),
    ];
    return Scaffold(
      backgroundColor: _ink,
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(dots.length, (i) {
              return TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 500 + i * 150),
                curve: Curves.elasticOut,
                builder: (_, v, _) => Container(
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  width: 30,
                  height: 30 + 40 * v,
                  decoration: BoxDecoration(
                      color: dots[i], borderRadius: BorderRadius.circular(15)),
                ),
              );
            }),
          ),
          const SizedBox(height: 28),
          const Text('ColorPop',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1)),
          const Text('Palettes that pop',
              style: TextStyle(color: Colors.white60)),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Color logic

enum Harmony { random, analogous, complementary, triadic, monochrome }

extension HarmonyX on Harmony {
  String get label => const [
        'Random',
        'Analogous',
        'Complementary',
        'Triadic',
        'Monochrome'
      ][index];
}

String toHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

Color fromHex(String hex) =>
    Color(int.parse(hex.replaceFirst('#', ''), radix: 16) | 0xFF000000);

/// Picks black or white text for readable contrast on [c].
Color onColor(Color c) =>
    c.computeLuminance() > 0.45 ? const Color(0xFF111111) : Colors.white;

List<Color> generatePalette(Harmony h, Random r, {int count = 5}) {
  final base = r.nextDouble() * 360;
  double jitter(double range) => (r.nextDouble() - 0.5) * range;
  HSLColor hsl(double hue, double s, double l) => HSLColor.fromAHSL(
      1, (hue % 360 + 360) % 360, s.clamp(0.0, 1.0), l.clamp(0.0, 1.0));

  final colors = <HSLColor>[];
  for (var i = 0; i < count; i++) {
    switch (h) {
      case Harmony.random:
        colors.add(hsl(r.nextDouble() * 360, 0.45 + r.nextDouble() * 0.45,
            0.35 + r.nextDouble() * 0.4));
      case Harmony.analogous:
        colors.add(hsl(base + (i - 2) * 22 + jitter(8),
            0.55 + jitter(0.2), 0.3 + i * 0.12 + jitter(0.05)));
      case Harmony.complementary:
        final hue = i.isEven ? base : base + 180;
        colors.add(hsl(hue + jitter(10), 0.6 + jitter(0.2),
            0.25 + i * 0.13 + jitter(0.04)));
      case Harmony.triadic:
        colors.add(hsl(base + (i % 3) * 120 + jitter(8), 0.6 + jitter(0.2),
            0.4 + (i ~/ 3) * 0.2 + jitter(0.1)));
      case Harmony.monochrome:
        colors.add(hsl(base, 0.5 + jitter(0.2), 0.18 + i * 0.16));
    }
  }
  return colors.map((c) => c.toColor()).toList();
}

class Favorite {
  Favorite(this.id, this.colors, this.harmony, this.savedAt);
  final String id;
  final List<String> colors;
  final String harmony;
  final DateTime savedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'colors': colors,
        'harmony': harmony,
        'at': savedAt.toIso8601String(),
      };
  factory Favorite.fromJson(Map<String, dynamic> j) => Favorite(
        j['id'] as String,
        (j['colors'] as List).cast<String>(),
        j['harmony'] as String,
        DateTime.parse(j['at'] as String),
      );
}

class Store {
  static const _k = 'colorpop.favorites.v1';
  static Future<List<Favorite>> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_k);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => Favorite.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<void> save(List<Favorite> f) async =>
      (await SharedPreferences.getInstance())
          .setString(_k, jsonEncode(f.map((e) => e.toJson()).toList()));
}

Future<void> copyHex(BuildContext context, String hex) async {
  await Clipboard.setData(ClipboardData(text: hex));
  HapticFeedback.selectionClick();
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 1),
      content: Row(children: [
        Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
                color: fromHex(hex), shape: BoxShape.circle)),
        const SizedBox(width: 10),
        Text('$hex copied'),
      ]),
    ));
}

// ---------------------------------------------------------------- Shell

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.random});
  final Random? random;
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  List<Favorite> _favs = [];

  @override
  void initState() {
    super.initState();
    Store.load().then((f) {
      if (mounted) setState(() => _favs = f);
    });
  }

  bool _isSaved(List<String> hexes) =>
      _favs.any((f) => f.colors.join() == hexes.join());

  void _toggleFav(List<String> hexes, String harmony) {
    setState(() {
      final existing =
          _favs.where((f) => f.colors.join() == hexes.join()).toList();
      if (existing.isNotEmpty) {
        _favs.remove(existing.first);
      } else {
        _favs.insert(
            0,
            Favorite(DateTime.now().microsecondsSinceEpoch.toString(), hexes,
                harmony, DateTime.now()));
      }
    });
    Store.save(_favs);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: [
        GeneratorPage(
            random: widget.random, isSaved: _isSaved, onToggleFav: _toggleFav),
        FavoritesPage(
          favorites: _favs,
          onDelete: (f) {
            setState(() => _favs.remove(f));
            Store.save(_favs);
          },
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.palette_outlined),
              selectedIcon: Icon(Icons.palette),
              label: 'Generate'),
          NavigationDestination(
              icon: Badge(
                isLabelVisible: _favs.isNotEmpty,
                label: Text('${_favs.length}'),
                child: const Icon(Icons.favorite_border),
              ),
              selectedIcon: const Icon(Icons.favorite),
              label: 'Favorites'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Generator

class GeneratorPage extends StatefulWidget {
  const GeneratorPage(
      {super.key,
      this.random,
      required this.isSaved,
      required this.onToggleFav});
  final Random? random;
  final bool Function(List<String>) isSaved;
  final void Function(List<String>, String) onToggleFav;

  @override
  State<GeneratorPage> createState() => _GeneratorPageState();
}

class _GeneratorPageState extends State<GeneratorPage> {
  late final Random _r = widget.random ?? Random();
  Harmony _harmony = Harmony.random;
  late final List<Color> _colors = generatePalette(_harmony, _r);
  final List<bool> _locked = List.filled(5, false);

  void _generate() {
    HapticFeedback.lightImpact();
    final fresh = generatePalette(_harmony, _r);
    setState(() {
      for (var i = 0; i < _colors.length; i++) {
        if (!_locked[i]) _colors[i] = fresh[i];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hexes = _colors.map(toHex).toList();
    final saved = widget.isSaved(hexes);
    return SafeArea(
      bottom: false,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
          child: Row(children: [
            const Text('ColorPop',
                style: TextStyle(
                    fontSize: 26, fontWeight: FontWeight.w900, color: _ink)),
            const Spacer(),
            IconButton(
              tooltip: saved ? 'Remove from favorites' : 'Save to favorites',
              onPressed: () => widget.onToggleFav(hexes, _harmony.label),
              icon: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: Icon(saved ? Icons.favorite : Icons.favorite_border,
                    key: ValueKey(saved), color: _pink),
              ),
            ),
          ]),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: Harmony.values
                .map((h) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(h.label),
                        selected: h == _harmony,
                        onSelected: (_) {
                          setState(() => _harmony = h);
                          _generate();
                        },
                      ),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Column(
                children: List.generate(_colors.length, (i) {
                  final c = _colors[i];
                  final fg = onColor(c);
                  return Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOutCubic,
                      color: c,
                      child: InkWell(
                        onTap: () => copyHex(context, hexes[i]),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(children: [
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(hexes[i],
                                      style: TextStyle(
                                          color: fg,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1)),
                                  Text(
                                    'RGB ${(c.r * 255).round()}, ${(c.g * 255).round()}, ${(c.b * 255).round()}',
                                    style: TextStyle(
                                        color: fg.withValues(alpha: 0.7),
                                        fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: _locked[i] ? 'Unlock color' : 'Lock color',
                              onPressed: () =>
                                  setState(() => _locked[i] = !_locked[i]),
                              icon: Icon(
                                _locked[i]
                                    ? Icons.lock_rounded
                                    : Icons.lock_open_rounded,
                                color: fg.withValues(
                                    alpha: _locked[i] ? 1 : 0.5),
                              ),
                            ),
                            Icon(Icons.copy_rounded,
                                size: 18, color: fg.withValues(alpha: 0.5)),
                          ]),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: _ink,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18))),
              onPressed: _generate,
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text('Generate palette',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Favorites

class FavoritesPage extends StatelessWidget {
  const FavoritesPage(
      {super.key, required this.favorites, required this.onDelete});
  final List<Favorite> favorites;
  final ValueChanged<Favorite> onDelete;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: favorites.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.favorite_border_rounded,
                      size: 72, color: _pink.withValues(alpha: 0.35)),
                  const SizedBox(height: 14),
                  const Text('No favorites yet',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('Tap the heart on a palette you love to keep it here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade600)),
                ]),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Favorites',
                    style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: _ink)),
                const SizedBox(height: 12),
                ...favorites.map((f) => Dismissible(
                      key: ValueKey(f.id),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) => onDelete(f),
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 24),
                        child: const Icon(Icons.delete, color: Colors.red),
                      ),
                      child: Card(
                        elevation: 0,
                        color: Colors.white,
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                        clipBehavior: Clip.antiAlias,
                        child: Column(children: [
                          SizedBox(
                            height: 72,
                            child: Row(
                              children: f.colors
                                  .map((h) => Expanded(
                                        child: InkWell(
                                          onTap: () => copyHex(context, h),
                                          child: Container(
                                            color: fromHex(h),
                                            alignment: Alignment.bottomCenter,
                                            padding:
                                                const EdgeInsets.only(bottom: 6),
                                            child: Text(h.substring(1),
                                                style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        onColor(fromHex(h)))),
                                          ),
                                        ),
                                      ))
                                  .toList(),
                            ),
                          ),
                          ListTile(
                            dense: true,
                            title: Text(f.harmony,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            subtitle: const Text('Tap a swatch to copy · swipe to delete'),
                            trailing: IconButton(
                              tooltip: 'Copy all',
                              icon: const Icon(Icons.copy_all_rounded),
                              onPressed: () =>
                                  copyHex(context, f.colors.join(', ')),
                            ),
                          ),
                        ]),
                      ),
                    )),
              ],
            ),
    );
  }
}
