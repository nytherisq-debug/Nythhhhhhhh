// language: Dart, file: main.dart, target: Android 12+, Flutter 3.x
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));
  runApp(const ZenoKittyApp());
}

class ZenoKittyApp extends StatelessWidget {
  const ZenoKittyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zeno Kitty Auto',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0B0F1A),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF7C5CFF),
          secondary: Color(0xFF00E5A8),
          surface: Color(0xFF141B2D),
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
        useMaterial3: true,
      ),
      home: const RootGate(),
    );
  }
}

// ─── CONFIG ───────────────────────────────────────────────────────────────
class Cfg {
  static const String baseMyTel = 'https://apis.mytel.com.mm';
  static const String baseKitty = 'https://kittyfall.com.mm';
  static const String baseZeno = 'https://zenomodz.com';
  static const String appVersion = '2.0.0-open';
  static const String buildVersion = '300';
  static const int minDelay = 30;
  static const int maxDelay = 35;
  static const String ua = 'ZenoMyID-KittyFall/1.0';
  static const String okUa = 'okhttp/4.12.0';
}

// ─── SESSION ──────────────────────────────────────────────────────────────
class Session {
  String? accessToken;
  String? msisdn;
  String? deviceId;
  String? transId;
  int currentLevel = 1;
  int totalPoints = 0;
  int successCount = 0;
  int failCount = 0;
  bool running = false;
  bool loggedIn = false;

  static final Session _i = Session._();
  factory Session() => _i;
  Session._();

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    accessToken = p.getString('token');
    msisdn = p.getString('msisdn');
    deviceId = p.getString('deviceId') ?? _genDeviceId();
    currentLevel = p.getInt('level') ?? 1;
    totalPoints = p.getInt('points') ?? 0;
    loggedIn = accessToken != null && accessToken!.isNotEmpty;
    await p.setString('deviceId', deviceId!);
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    if (accessToken != null) await p.setString('token', accessToken!);
    if (msisdn != null) await p.setString('msisdn', msisdn!);
    await p.setInt('level', currentLevel);
    await p.setInt('points', totalPoints);
  }

  Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await p.clear();
    accessToken = null;
    msisdn = null;
    currentLevel = 1;
    totalPoints = 0;
    loggedIn = false;
    deviceId = _genDeviceId();
  }

  String _genDeviceId() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  String newTransId() {
    transId = const Uuid().v4().replaceAll('-', '');
    return transId!;
  }
}

// ─── API ──────────────────────────────────────────────────────────────────
class Api {
  static final _client = http.Client();

  static Future<Map<String, dynamic>> checkAccount(String phone) async {
    final uri = Uri.parse(
        '${Cfg.baseMyTel}/myid/authen/v1.0/v2/login/action/check-account?phoneNumber=$phone');
    final r = await _client.get(uri, headers: {
      'accept-language': 'en',
      'user-agent': Cfg.okUa,
      'accept-encoding': 'gzip',
    });
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> validateOtp({
    required String phone,
    required String otp,
    required String deviceId,
  }) async {
    final uri = Uri.parse(
        '${Cfg.baseMyTel}/myid/authen/v1.0/login/method/otp/validate-otp');
    final body = {
      'appVersion': Cfg.appVersion,
      'buildVersionApp': Cfg.buildVersion,
      'deviceId': deviceId,
      'imei': deviceId,
      'os': 'ANDROID Redmi Redmi K30 5G',
      'osApp': 'ANDROID',
      'password': otp,
      'phoneNumber': phone,
      'version': '12',
    };
    final r = await _client.post(uri,
        headers: {
          'accept-language': 'en',
          'user-agent': Cfg.okUa,
          'content-type': 'application/json; charset=UTF-8',
          'accept-encoding': 'gzip',
        },
        body: jsonEncode(body));
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> saveLevel({
    required String token,
    required String msisdn,
    required String transId,
    required int level,
    int score = 0,
    String gameType = 'Hard',
    int gameOver = 0,
  }) async {
    final uri = Uri.parse('${Cfg.baseKitty}/Game/SaveLevelResult');
    final body = {
      'token': token,
      'msisdn': msisdn.startsWith('95') ? msisdn : '95$msisdn',
      'transId': transId,
      'level': level,
      'score': score,
      'gameType': gameType,
      'gameOver': gameOver,
    };
    final r = await _client.post(uri,
        headers: {
          'accept': '*/*',
          'origin': 'https://kittyfall.com.mm',
          'referer': 'https://kittyfall.com.mm/catpuzzle/index.html',
          'user-agent': Cfg.ua,
          'content-type': 'application/json; charset=utf-8',
          'accept-encoding': 'gzip',
          'cookie': 'kf_channel=myid',
        },
        body: jsonEncode(body));
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> messageJson() async {
    final t = DateTime.now().millisecondsSinceEpoch;
    final uri = Uri.parse('${Cfg.baseZeno}/mytel/message.json?t=$t');
    final r = await _client.get(uri, headers: {
      'cache-control': 'no-cache',
      'accept-encoding': 'gzip',
      'user-agent': Cfg.okUa,
    });
    return jsonDecode(r.body) as Map<String, dynamic>;
  }
}

// ─── ROOT ─────────────────────────────────────────────────────────────────
class RootGate extends StatefulWidget {
  const RootGate({super.key});
  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> {
  bool ready = false;

  @override
  void initState() {
    super.initState();
    Session().load().then((_) => setState(() => ready = true));
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: Color(0xFF7C5CFF))),
      );
    }
    return Session().loggedIn ? const Dashboard() : const LoginScreen();
  }
}

// ─── LOGIN ────────────────────────────────────────────────────────────────
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final phoneCtrl = TextEditingController();
  final otpCtrl = TextEditingController();
  bool stepOtp = false;
  bool loading = false;
  String? error;

  Future<void> _check() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      String phone = phoneCtrl.text.trim().replaceAll(RegExp(r'[^0-9]'), '');
      if (phone.startsWith('959')) phone = phone.substring(2);
      if (phone.startsWith('09')) phone = phone.substring(1);
      if (!phone.startsWith('9')) phone = '9$phone';
      final res = await Api.checkAccount(phone);
      if (res['errorCode'] == 200 && res['result']?['verify'] == true) {
        setState(() {
          stepOtp = true;
          Session().msisdn = phone;
        });
      } else {
        setState(() => error = 'Account not found / not verified');
      }
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      setState(() => loading = false);
    }
  }

  Future<void> _otp() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final phone = Session().msisdn!;
      final otp = otpCtrl.text.trim();
      final res = await Api.validateOtp(
        phone: phone,
        otp: otp,
        deviceId: Session().deviceId!,
      );
      if (res['errorCode'] == 200 && res['result']?['access_token'] != null) {
        Session().accessToken = res['result']['access_token'] as String;
        Session().loggedIn = true;
        await Session().save();
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const Dashboard()),
        );
      } else {
        setState(() => error = res['message']?.toString() ?? 'OTP failed');
      }
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B0F1A), Color(0xFF1A1035), Color(0xFF0B0F1A)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const SizedBox(height: 40),
                  _LogoPulse(),
                  const SizedBox(height: 28),
                  Text(
                    'ZENO KITTY',
                    style: GoogleFonts.orbitron(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 4,
                      color: Colors.white,
                    ),
                  ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.2),
                  const SizedBox(height: 6),
                  Text(
                    'AUTO PLAY · MAX REWARD',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      letterSpacing: 3,
                      color: const Color(0xFF00E5A8),
                    ),
                  ),
                  const SizedBox(height: 48),
                  if (!stepOtp) ...[
                    _GlassField(
                      controller: phoneCtrl,
                      hint: '09xxxxxxxxx',
                      icon: Icons.phone_android_rounded,
                      keyboard: TextInputType.phone,
                    ),
                    const SizedBox(height: 16),
                    _PrimaryBtn(
                      label: loading ? 'CHECKING…' : 'CONTINUE',
                      onTap: loading ? null : _check,
                    ),
                  ] else ...[
                    Text(
                      'OTP sent to 0${Session().msisdn}',
                      style: const TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                    const SizedBox(height: 16),
                    _GlassField(
                      controller: otpCtrl,
                      hint: '6-digit OTP',
                      icon: Icons.lock_outline_rounded,
                      keyboard: TextInputType.number,
                      maxLen: 6,
                    ),
                    const SizedBox(height: 16),
                    _PrimaryBtn(
                      label: loading ? 'VERIFYING…' : 'LOGIN',
                      onTap: loading ? null : _otp,
                    ),
                    TextButton(
                      onPressed: () => setState(() => stepOtp = false),
                      child: const Text('Change number', style: TextStyle(color: Colors.white54)),
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 16),
                    Text(error!, style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 13)),
                  ],
                  const SizedBox(height: 60),
                  Text(
                    'exact flow · SaveLevelResult · 30-35s delay',
                    style: TextStyle(color: Colors.white.withOpacity(0.25), fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── DASHBOARD ────────────────────────────────────────────────────────────
class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> with TickerProviderStateMixin {
  final logs = <LogLine>[];
  final scrollCtrl = ScrollController();
  Timer? _tick;
  int countdown = 0;
  late AnimationController _ringCtrl;
  late AnimationController _pulseCtrl;
  int targetLevel = 50;
  bool useHard = true;

  @override
  void initState() {
    super.initState();
    _ringCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);
    _log('session ready · level ${Session().currentLevel}');
  }

  @override
  void dispose() {
    _tick?.cancel();
    _ringCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  void _log(String msg, {bool ok = true}) {
    setState(() {
      logs.insert(0, LogLine(msg, DateTime.now(), ok));
      if (logs.length > 80) logs.removeLast();
    });
  }

  Future<void> _start() async {
    if (Session().running) return;
    setState(() => Session().running = true);
    _log('auto-play started · target L$targetLevel');
    while (Session().running && Session().currentLevel <= targetLevel) {
      final level = Session().currentLevel;
      final delay = Cfg.minDelay + Random().nextInt(Cfg.maxDelay - Cfg.minDelay + 1);
      setState(() => countdown = delay);
      _tick?.cancel();
      _tick = Timer.periodic(const Duration(seconds: 1), (t) {
        if (countdown <= 0) {
          t.cancel();
          return;
        }
        setState(() => countdown--);
      });
      await Future.delayed(Duration(seconds: delay));
      if (!Session().running) break;

      final tid = Session().newTransId();
      _log('→ L$level  Hard  score=0  tid=${tid.substring(0, 8)}…');
      try {
        final res = await Api.saveLevel(
          token: Session().accessToken!,
          msisdn: Session().msisdn!,
          transId: tid,
          level: level,
          score: 0,
          gameType: useHard ? 'Hard' : 'Easy',
          gameOver: 0,
        );
        final ok = res['success'] == true;
        final reward = res['rewardValue'] ?? 0;
        final scoreR = res['score'] ?? '0';
        if (ok) {
          Session().successCount++;
          final pts = int.tryParse(scoreR.toString()) ?? 0;
          Session().totalPoints += pts;
          _log('✓ L$level  +$scoreR pts  reward=$reward', ok: true);
        } else {
          Session().failCount++;
          _log('✗ L$level  ${res['message'] ?? 'fail'}', ok: false);
        }
        Session().currentLevel = level + 1;
        await Session().save();
        setState(() {});
      } catch (e) {
        Session().failCount++;
        _log('✗ L$level  net: $e', ok: false);
        await Future.delayed(const Duration(seconds: 5));
      }
    }
    setState(() {
      Session().running = false;
      countdown = 0;
    });
    _log(Session().currentLevel > targetLevel ? 'target reached' : 'stopped');
  }

  void _stop() {
    setState(() => Session().running = false);
    _tick?.cancel();
    _log('stop requested');
  }

  Future<void> _logout() async {
    _stop();
    await Session().clear();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Session();
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF12182B), Color(0xFF0B0F1A)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _TopBar(onLogout: _logout),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  children: [
                    _StatusCard(
                      level: s.currentLevel,
                      points: s.totalPoints,
                      ok: s.successCount,
                      fail: s.failCount,
                      running: s.running,
                      countdown: countdown,
                      ring: _ringCtrl,
                      pulse: _pulseCtrl,
                    ),
                    const SizedBox(height: 18),
                    _ControlPanel(
                      running: s.running,
                      target: targetLevel,
                      onTarget: (v) => setState(() => targetLevel = v),
                      onStart: _start,
                      onStop: _stop,
                    ),
                    const SizedBox(height: 18),
                    _LogPanel(logs: logs),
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

// ─── WIDGETS ──────────────────────────────────────────────────────────────
class _LogoPulse extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFF7C5CFF), Color(0xFF00E5A8)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C5CFF).withOpacity(0.45),
            blurRadius: 28,
            spreadRadius: 4,
          ),
        ],
      ),
      child: const Icon(Icons.pets_rounded, size: 42, color: Colors.white),
    )
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .scale(begin: const Offset(1, 1), end: const Offset(1.06, 1.06), duration: 1400.ms);
  }
}

class _GlassField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final TextInputType keyboard;
  final int? maxLen;
  const _GlassField({
    required this.controller,
    required this.hint,
    required this.icon,
    required this.keyboard,
    this.maxLen,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        maxLength: maxLen,
        style: const TextStyle(color: Colors.white, fontSize: 16, letterSpacing: 1.2),
        decoration: InputDecoration(
          counterText: '',
          hintText: hint,
          hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
          prefixIcon: Icon(icon, color: const Color(0xFF7C5CFF)),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        ),
      ),
    );
  }
}

class _PrimaryBtn extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const _PrimaryBtn({required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: 200.ms,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: onTap == null
              ? null
              : const LinearGradient(colors: [Color(0xFF7C5CFF), Color(0xFF5B3FFF)]),
          color: onTap == null ? Colors.white12 : null,
          boxShadow: onTap == null
              ? null
              : [
                  BoxShadow(
                    color: const Color(0xFF7C5CFF).withOpacity(0.4),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            letterSpacing: 2,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final VoidCallback onLogout;
  const _TopBar({required this.onLogout});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
      child: Row(
        children: [
          Text(
            'KITTY AUTO',
            style: GoogleFonts.orbitron(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 2,
              color: Colors.white,
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: onLogout,
            icon: const Icon(Icons.logout_rounded, color: Colors.white54, size: 20),
          ),
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final int level, points, ok, fail, countdown;
  final bool running;
  final AnimationController ring, pulse;
  const _StatusCard({
    required this.level,
    required this.points,
    required this.ok,
    required this.fail,
    required this.running,
    required this.countdown,
    required this.ring,
    required this.pulse,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1A2240).withOpacity(0.9),
            const Color(0xFF141B2D).withOpacity(0.95),
          ],
        ),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7C5CFF).withOpacity(running ? 0.25 : 0.08),
            blurRadius: 24,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              AnimatedBuilder(
                animation: ring,
                builder: (_, __) {
                  return CustomPaint(
                    painter: _RingPainter(
                      progress: running ? ring.value : 0,
                      active: running,
                    ),
                    child: SizedBox(
                      width: 72,
                      height: 72,
                      child: Center(
                        child: Text(
                          running ? '$countdown' : 'L$level',
                          style: GoogleFonts.orbitron(
                            fontSize: running ? 22 : 18,
                            fontWeight: FontWeight.w700,
                            color: running ? const Color(0xFF00E5A8) : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      running ? 'RUNNING' : 'IDLE',
                      style: TextStyle(
                        color: running ? const Color(0xFF00E5A8) : Colors.white54,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.5,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Level $level',
                      style: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '$points pts total',
                      style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _MiniStat(label: 'OK', value: '$ok', color: const Color(0xFF00E5A8)),
              const SizedBox(width: 10),
              _MiniStat(label: 'FAIL', value: '$fail', color: const Color(0xFFFF6B6B)),
              const SizedBox(width: 10),
              _MiniStat(
                label: 'DELAY',
                value: '${Cfg.minDelay}-${Cfg.maxDelay}s',
                color: const Color(0xFF7C5CFF),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label, value;
  final Color color;
  const _MiniStat({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 10, letterSpacing: 1)),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final bool active;
  _RingPainter({required this.progress, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 4;
    final bg = Paint()
      ..color = Colors.white.withOpacity(0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawCircle(c, r, bg);
    if (active) {
      final fg = Paint()
        ..shader = const SweepGradient(
          colors: [Color(0xFF00E5A8), Color(0xFF7C5CFF), Color(0xFF00E5A8)],
        ).createShader(Rect.fromCircle(center: c, radius: r))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), -pi / 2, 2 * pi * progress, false, fg);
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.active != active;
}

class _ControlPanel extends StatelessWidget {
  final bool running;
  final int target;
  final ValueChanged<int> onTarget;
  final VoidCallback onStart, onStop;
  const _ControlPanel({
    required this.running,
    required this.target,
    required this.onTarget,
    required this.onStart,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('TARGET LEVEL', style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 11, letterSpacing: 1.5)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: const Color(0xFF7C5CFF),
                    inactiveTrackColor: Colors.white12,
                    thumbColor: const Color(0xFF00E5A8),
                    overlayColor: const Color(0xFF00E5A8).withOpacity(0.15),
                  ),
                  child: Slider(
                    value: target.toDouble().clamp(1, 100),
                    min: 1,
                    max: 100,
                    divisions: 99,
                    label: '$target',
                    onChanged: running ? null : (v) => onTarget(v.round()),
                  ),
                ),
              ),
              SizedBox(
                width: 40,
                child: Text('$target', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ActionBtn(
                  label: running ? 'RUNNING…' : 'START AUTO',
                  color: const Color(0xFF00E5A8),
                  onTap: running ? null : onStart,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ActionBtn(
                  label: 'STOP',
                  color: const Color(0xFFFF6B6B),
                  onTap: running ? onStop : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback? onTap;
  const _ActionBtn({required this.label, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: 200.ms,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: onTap == null ? color.withOpacity(0.15) : color.withOpacity(0.2),
          border: Border.all(color: onTap == null ? color.withOpacity(0.2) : color.withOpacity(0.5)),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: onTap == null ? color.withOpacity(0.4) : color,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class LogLine {
  final String msg;
  final DateTime ts;
  final bool ok;
  LogLine(this.msg, this.ts, this.ok);
}

class _LogPanel extends StatelessWidget {
  final List<LogLine> logs;
  const _LogPanel({required this.logs});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 260,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.35),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('LIVE LOG', style: TextStyle(color: Colors.white.withOpacity(0.35), fontSize: 11, letterSpacing: 1.5)),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: logs.length,
              itemBuilder: (_, i) {
                final l = logs[i];
                final t = '${l.ts.hour.toString().padLeft(2, '0')}:${l.ts.minute.toString().padLeft(2, '0')}:${l.ts.second.toString().padLeft(2, '0')}';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '[$t] ${l.msg}',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: l.ok ? const Color(0xFF9AE6B4) : const Color(0xFFFEB2B2),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
