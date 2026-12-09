import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scene/scene.dart' as scene;
import 'package:flutter_scene/gpu.dart' as gpu;
import 'package:google_fonts/google_fonts.dart';
import 'package:posfrontend/features/auth/presentation/screens/login_screen.dart';
import 'package:posfrontend/features/onboarding/presentation/widgets/live_camera_feed.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Fixed brand colours for the welcome screen.
///
/// This page is a piece of brand artwork: it deliberately does not inherit the
/// app theme, so it looks identical in light and dark mode. The values match
/// the product's real tokens (violet #7952DB, ink #15131C) so the phone preview
/// reads as the same app the visitor is about to sign into.
class _Palette {
  static const page = Color(0xFFF8F6FD);
  static const pageDeep = Color(0xFFF2EDFC);
  static const ink = Color(0xFF15131C);
  static const muted = Color(0xFF6F6A7E);
  static const faint = Color(0xFF9B96AA);
  static const surface = Color(0xFFFFFFFF);
  static const chip = Color(0xFFF4F1FA);
  static const border = Color(0xFFECE7F5);
  static const borderStrong = Color(0xFFDCD3EE);
  static const primary = Color(0xFF7952DB);
  static const primaryDeep = Color(0xFF6338C9);
  static const primarySoft = Color(0xFFF1EBFF);
  static const mint = Color(0xFF16A34A);
  static const mintSoft = Color(0xFFE8F8EE);
  static const amber = Color(0xFFF59E0B);

  static const brandGradient = [Color(0xFF7952DB), Color(0xFF9C74FF)];
  static const heroGradient = [Color(0xFF6F45D6), Color(0xFF9566F2)];
}

/// One fixed, internally consistent SmartPOS sample used throughout the
/// onboarding preview (not live shop data).
class _SmartPOSSample {
  static const productName = 'Iced Latte';

  static const priceLabel = 'MMK 4,500';
  static const costLabel = 'MMK 2,700';
  static const profitLabel = 'MMK 1,800';
  static const marginLabel = '40%';

  static const secondProduct = 'Butter Croissant';
  static const secondPriceLabel = 'MMK 3,500';
  static const saleTotalLabel = 'MMK 8,000';
}

/// First screen for a signed-out visitor: a live 3D product preview, one clear
/// promise, and one obvious next step.
class GetStartedScreen extends StatelessWidget {
  const GetStartedScreen({super.key});

  /// There is no backend behind a "create account" flow here, so the app's own
  /// sign-in is the honest next step.
  void _goToLogin(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _Palette.page,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: _Palette.page,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: Stack(
          children: [
            const Positioned.fill(child: _PageBackdrop()),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final height = constraints.maxHeight;
                  final compact = height < 720;
                  final tiny = height < 590;
                  final headlineSize = (constraints.maxWidth * 0.084).clamp(
                    23.0,
                    33.0,
                  );

                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 470),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          compact ? 8 : 14,
                          20,
                          compact ? 10 : 18,
                        ),
                        child: Column(
                          children: [
                            const _BrandBar(),
                            SizedBox(height: compact ? 12 : 20),
                            const Expanded(child: _PhoneStage()),
                            SizedBox(height: compact ? 12 : 18),
                            _HeroHeadline(size: headlineSize),
                            if (!tiny) ...[
                              const SizedBox(height: 10),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                child: Text(
                                  'Scan products, ring up sales, print receipts '
                                  'and read today’s numbers — all in one place.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.poppins(
                                    fontSize: compact ? 12 : 13,
                                    height: 1.5,
                                    color: _Palette.muted,
                                  ),
                                ),
                              ),
                            ],
                            SizedBox(height: compact ? 12 : 18),
                            _GetStartedButton(onTap: () => _goToLogin(context)),
                            if (!tiny) ...[
                              const SizedBox(height: 4),
                              _SignInRow(onTap: () => _goToLogin(context)),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Page chrome
// -----------------------------------------------------------------------------

class _BrandBar extends StatelessWidget {
  const _BrandBar();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _Palette.brandGradient,
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: _Palette.primary.withValues(alpha: 0.28),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: const Icon(
            Icons.storefront_rounded,
            color: Colors.white,
            size: 19,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'SmartPOS',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.45,
              color: _Palette.ink,
            ),
          ),
        ),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 110),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _Palette.surface.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _Palette.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PulseDot(),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Live preview',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: _Palette.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PulseDot extends StatefulWidget {
  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: _Palette.mint,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: _Palette.mint.withValues(alpha: 0.22 + 0.18 * t),
                blurRadius: 4 + 4 * t,
                spreadRadius: 1 + t,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HeroHeadline extends StatelessWidget {
  const _HeroHeadline({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.poppins(
      fontSize: size,
      height: 1.02,
      fontWeight: FontWeight.w700,
      letterSpacing: -1.1,
      color: _Palette.ink,
    );

    return Column(
      children: [
        Text('Everything you need', textAlign: TextAlign.center, style: style),
        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF6338C9), Color(0xFFA17BFF)],
          ).createShader(bounds),
          blendMode: BlendMode.srcIn,
          child: Text(
            'to run your shop.',
            textAlign: TextAlign.center,
            style: style.copyWith(color: Colors.white),
          ),
        ),
      ],
    );
  }
}

class _GetStartedButton extends StatelessWidget {
  const _GetStartedButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: _Palette.brandGradient,
          ),
          boxShadow: [
            BoxShadow(
              color: _Palette.primary.withValues(alpha: 0.30),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Get started',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      letterSpacing: 0.1,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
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

class _SignInRow extends StatelessWidget {
  const _SignInRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: _Palette.muted,
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text.rich(
        TextSpan(
          text: 'Already have an account?  ',
          style: GoogleFonts.poppins(fontSize: 11.5, color: _Palette.muted),
          children: [
            TextSpan(
              text: 'Sign in',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _Palette.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhoneStage extends StatelessWidget {
  const _PhoneStage();

  @override
  Widget build(BuildContext context) {
    // No stage background or panel: the phone floats directly on the same
    // page backdrop as the rest of the welcome screen. Only the phone's own
    // contact shadow remains.
    return Semantics(
      container: true,
      label: 'Animated preview of SmartPOS on a phone',
      child: ExcludeSemantics(
        child: Stack(
          children: [
            const Positioned.fill(child: _AnimatedPhone()),
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.62),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: _Palette.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'photoshoot',
                      style: GoogleFonts.poppins(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w600,
                        color: _Palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageBackdrop extends StatelessWidget {
  const _PageBackdrop();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_Palette.page, Color(0xFFFDFCFF), _Palette.pageDeep],
              ),
            ),
          ),
        ),
        const Positioned(
          top: -170,
          left: -130,
          child: _Glow(380, Color(0xFF7952DB), 0.16),
        ),
        const Positioned(
          top: 160,
          right: -170,
          child: _Glow(340, Color(0xFFFF9E7A), 0.12),
        ),
        const Positioned(
          bottom: -160,
          left: -120,
          child: _Glow(360, Color(0xFF8B5CF6), 0.10),
        ),
        const Positioned.fill(child: CustomPaint(painter: _DotGridPainter())),
      ],
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow(this.size, this.color, this.opacity);

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: opacity * 0.35),
              color.withValues(alpha: 0),
            ],
            stops: const [0.0, 0.48, 1.0],
          ),
        ),
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = _Palette.ink.withValues(alpha: 0.035);
    const gap = 26.0;
    for (var y = 14.0; y < size.height; y += gap) {
      for (var x = 14.0; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1.15, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// -----------------------------------------------------------------------------
// 3D phone (flutter_scene)
// -----------------------------------------------------------------------------

/// Drives the live phone preview.
///
/// One controller loop keeps the phone transform, the mini-screen and the
/// camera lifecycle in sync:
///
///   fly in → scan → product details → checkout → receipt → dashboard
///   → detail zoom → fly out
///
/// Every beat holds long enough to read. The phone enters from the left at a
/// steep angle, settles, punches through each screen one at a time, pushes in
/// on the dashboard's numbers, then leaves to the right before the loop starts
/// again.
class _AnimatedPhone extends StatefulWidget {
  const _AnimatedPhone();

  @override
  State<_AnimatedPhone> createState() => _AnimatedPhoneState();
}

class _AnimatedPhoneState extends State<_AnimatedPhone>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // One beat per screen. Slow enough to read, quick enough to feel alive.
  static const _introSeconds = 1.8;
  static const _cameraSeconds = 6.0;
  static const _formSeconds = 4.8;
  static const _sellSeconds = 4.8;
  static const _printSeconds = 4.8;
  static const _dashboardSeconds = 5.4;

  // Cinematic finish: push into the dashboard numbers, hold, pull back out,
  // then let the phone leave frame.
  static const _zoomInSeconds = 1.5;
  static const _zoomHoldSeconds = 1.8;
  static const _zoomOutSeconds = 1.5;
  static const _outroSeconds = 1.7;

  static const _cameraStart = _introSeconds;
  static const _cameraEnd = _cameraStart + _cameraSeconds;
  static const _formEnd = _cameraEnd + _formSeconds;
  static const _sellEnd = _formEnd + _sellSeconds;
  static const _printEnd = _sellEnd + _printSeconds;
  static const _dashboardEnd = _printEnd + _dashboardSeconds;
  static const _zoomInEnd = _dashboardEnd + _zoomInSeconds;
  static const _zoomHoldEnd = _zoomInEnd + _zoomHoldSeconds;
  static const _zoomOutEnd = _zoomHoldEnd + _zoomOutSeconds;
  static const _exitStart = _zoomOutEnd;
  static const _loopSeconds = _exitStart + _outroSeconds;

  static const _phoneAsset = 'assets/phone3d/iphone_18_pro_max_black.glb';
  static const _phoneHeight = 1.0;
  static const _phoneScale = 1.08;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_loopSeconds * 1000).round()),
  );
  late final scene.Scene _scene = scene.Scene();
  final _screenController = _PhoneScreenController();
  final _camera = LiveCameraFeed();

  scene.Node? _phoneRoot;
  scene.WidgetComponent? _screenWidgetComponent;
  scene.PerspectiveCamera? _camera3d;
  bool _sceneCreated = false;
  bool _sceneReady = false;
  bool _cameraActive = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_onAnimationTick);
    _initializeScene();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduceMotion) {
      _controller.stop();
      _screenController.updateScreen(4, 1);
      _applyRestPose();
      _stopCamera();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _stopCamera();
    }
  }

  void _onAnimationTick() {
    if (_reduceMotion) return;

    final seconds = _controller.value * _loopSeconds;
    final (screen, progress) = _stageAt(_controller.value);
    _screenController.updateScreen(screen, progress);

    final root = _phoneRoot;
    if (root != null) {
      // Cinematic timeline: fly in from the left, settle, do the demo, push
      // into the dashboard numbers, pull back, then leave to the right.
      final enter = _segment(seconds, 0, _introSeconds, Curves.easeOutCubic);
      final exit = _segment(
        seconds,
        _exitStart,
        _loopSeconds,
        Curves.easeInCubic,
      );
      final zoomIn = _segment(
        seconds,
        _dashboardEnd,
        _zoomInEnd,
        Curves.easeInOutCubic,
      );
      final zoomOut = _segment(
        seconds,
        _zoomHoldEnd,
        _zoomOutEnd,
        Curves.easeInOutCubic,
      );
      final zoom = zoomIn * (1 - zoomOut);

      // A tiny recoil when the shutter fires makes the shot feel physical.
      var punch = 0.0;
      if (screen == 0 && seconds > _cameraStart) {
        final u = ((progress - 0.66) / 0.12).clamp(0.0, 1.0);
        punch = math.sin(u * math.pi);
      }

      // Float only while the phone is at rest; close-ups stay rock steady.
      final calm = 1 - 0.85 * zoom;
      final restYaw = -0.07 + 0.035 * math.sin(seconds * 0.42) * calm;
      final floatY = 0.012 * math.sin(seconds * 0.9) * enter * calm;
      final floatX = -0.015 * math.sin(seconds * 0.46) * enter * calm;

      final scale =
          _phoneScale *
          (0.86 + 0.14 * enter) *
          (1 + 0.78 * zoom) *
          (1 - 0.10 * exit) *
          (1 + 0.025 * punch);

      // The dashboard hero (today's sales + chart) sits above the screen
      // centre; shift the enlarged phone down so that detail lands mid-stage.
      final detailY = -0.30 * scale * zoom;

      final x = floatX - 1.35 * (1 - enter) + 1.65 * exit;
      final y = floatY + detailY - 0.006 * punch - 0.04 * exit;
      final z = -0.35 * (1 - enter);

      final yaw =
          (-1.08 + (restYaw + 1.08) * enter + 0.95 * exit) * (1 - 0.85 * zoom);
      final roll =
          -0.16 * (1 - enter) -
          0.10 * exit +
          0.02 * math.sin(seconds * 0.6) * enter * calm;

      root.position = vm.Vector3(x, y, z);
      root.rotation = vm.Quaternion.euler(yaw, 0, roll);
      root.scale = vm.Vector3.all(scale);
    }

    // The camera is only open while its beat is visible, and it closes right
    // after the shutter so the product form shows a genuinely frozen frame
    // instead of a moving viewfinder. Its LED is never left on while the
    // visitor reads the rest of the preview.
    if (screen == 0 && seconds > _cameraStart + 0.4 && progress < 0.80) {
      if (!_cameraActive) {
        _cameraActive = true;
        _camera.start();
      }
    } else if (_cameraActive) {
      _stopCamera();
    }
  }

  void _stopCamera() {
    _cameraActive = false;
    _camera.stop();
  }

  Future<void> _initializeScene() async {
    try {
      await scene.Scene.initializeStaticResources();
      if (!mounted) return;

      // Warm key light over the top-left shoulder, plus the studio IBL that
      // flutter_scene supplies by default. This gives the black body a lit
      // edge instead of the flat silhouette it had with IBL alone.
      _scene.directionalLight = scene.DirectionalLight(
        direction: vm.Vector3(0.35, -0.75, 0.55),
        color: vm.Vector3(1.0, 0.97, 0.93),
        intensity: 2.1,
      );
      _scene.environmentIntensity = 1.18;
      _scene.exposure = 1.02;

      final phoneNode = await scene.Node.fromGlbAsset(_phoneAsset);
      if (!mounted) {
        _scene.dispose();
        return;
      }

      // Normalise the model to a unit-height phone centred on the origin.
      final naturalBounds = phoneNode.combinedWorldBounds;
      var naturalCenter = vm.Vector3.zero();
      var naturalSize = vm.Vector3(0.46, _phoneHeight, 0.05);
      if (naturalBounds != null) {
        naturalCenter = naturalBounds.center;
        naturalSize = naturalBounds.max - naturalBounds.min;
      }

      final naturalHeight = naturalSize.y.abs() > 1e-6
          ? naturalSize.y.abs()
          : _phoneHeight;
      final unitScale = _phoneHeight / naturalHeight;

      final pivot = scene.Node(name: 'phone_pivot')
        ..scale = vm.Vector3.all(unitScale)
        ..position = vm.Vector3(
          -naturalCenter.x * unitScale,
          -naturalCenter.y * unitScale,
          -naturalCenter.z * unitScale,
        );
      pivot.add(phoneNode);

      _phoneRoot = scene.Node(name: 'phone_root')
        ..scale = vm.Vector3.all(_phoneScale)
        ..add(pivot);
      _scene.add(_phoneRoot!);

      _attachScreenWidget(phoneNode);

      final halfWidth = (naturalSize.x * unitScale) / 2;
      final halfDepth = (naturalSize.z * unitScale) / 2;
      final restBounds = vm.Aabb3.minMax(
        vm.Vector3(-halfWidth, -_phoneHeight / 2, -halfDepth),
        vm.Vector3(halfWidth, _phoneHeight / 2, halfDepth),
      );
      _camera3d = scene.PerspectiveCamera.framing(
        restBounds,
        direction: vm.Vector3(0, 0, -1),
        up: vm.Vector3(0, 1, 0),
        margin: 1.12,
        fovRadiansY: 30 * vm.degrees2Radians,
      );

      _sceneCreated = true;
      if (_reduceMotion) {
        _screenController.updateScreen(4, 1);
        _applyRestPose();
      } else {
        // Start the cinematic loop from the top the moment the phone can be
        // seen, so the left-side entrance is never spent behind the loading
        // frame.
        _screenController.updateScreen(0, 0);
        _controller
          ..reset()
          ..repeat();
      }
      if (!mounted) return;
      setState(() => _sceneReady = true);
    } catch (error, stackTrace) {
      debugPrint('GetStartedScreen 3D preview failed to load: $error');
      debugPrint('$stackTrace');
      _sceneCreated = false;
      // The flat phone fallback is already on screen behind the 3D view; this
      // rebuild simply settles it in place.
      if (mounted) setState(() {});
    }
  }

  void _applyRestPose() {
    final root = _phoneRoot;
    if (root == null) return;
    root.position = vm.Vector3.zero();
    root.rotation = vm.Quaternion.axisAngle(vm.Vector3(0, 1, 0), -0.07);
    root.scale = vm.Vector3.all(_phoneScale);
  }

  void _attachScreenWidget(scene.Node modelRoot) {
    scene.Node? screenNode = modelRoot.getChildByName('Front_Screen');
    if (screenNode == null) {
      for (final meshNode in modelRoot.meshNodes) {
        final nodeName = meshNode.name.toLowerCase();
        final materialNames =
            meshNode.mesh?.primitives
                .map((p) => p.material.name.toLowerCase())
                .join(' ') ??
            '';
        if (nodeName.contains('screen') || materialNames.contains('screen')) {
          screenNode = meshNode;
          break;
        }
      }
    }
    if (screenNode == null || screenNode.mesh == null) return;

    var aspect = 0.46;
    final screenBounds = screenNode.combinedWorldBounds;
    if (screenBounds != null) {
      final size = screenBounds.max - screenBounds.min;
      if (size.x > 1e-6 && size.y > 1e-6) {
        aspect = size.x / size.y;
      }
    }

    const screenWidth = 430.0;
    final screenHeight = screenWidth / aspect;

    // Unlit + display-referred: the UI texture reaches the glass with exactly
    // the colours it was authored in, no tone curve or lighting on top.
    final primitive = screenNode.mesh!.primitives.first;
    final material = scene.UnlitMaterial()
      ..displayReferred = true
      ..baseColorFactor = vm.Vector4(1, 1, 1, 1)
      ..depthLayer = 1
      ..depthBias = 0.001;
    primitive.material = material;
    primitive.castsShadow = false;

    _screenWidgetComponent = scene.WidgetComponent.bindOnly(
      child: _PhoneScreenWidget(
        controller: _screenController,
        camera: _camera,
        width: screenWidth,
        height: screenHeight,
      ),
      size: Size(screenWidth, screenHeight),
      pixelRatio: 1.5,
      update: scene.WidgetUpdatePolicy.interval(
        const Duration(milliseconds: 32),
      ),
      bind: (gpu.Texture texture) {
        material.baseColorTexture = scene.GpuTextureSource(texture);
      },
    );
    screenNode.addComponent(_screenWidgetComponent!);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopCamera();
    _camera.dispose();
    _screenWidgetComponent = null;
    _phoneRoot = null;
    if (_sceneCreated) {
      _scene.dispose();
      _sceneCreated = false;
    }
    _controller.removeListener(_onAnimationTick);
    _controller.dispose();
    _screenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;

        return Stack(
          fit: StackFit.expand,
          children: [
            if (_sceneReady) _buildShadow(width, height),
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _sceneReady
                    ? TweenAnimationBuilder<double>(
                        key: const ValueKey('phone-3d'),
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, child) =>
                            Opacity(opacity: value, child: child),
                        child: scene.SceneView(
                          _scene,
                          camera: _camera3d!,
                          warmUp: true,
                        ),
                      )
                    : _FlatPhone(
                        key: const ValueKey('phone-2d'),
                        controller: _screenController,
                        camera: _camera,
                      ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildShadow(double width, double height) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final seconds = _controller.value * _loopSeconds;
        final enter = _segment(seconds, 0, _introSeconds, Curves.easeOutCubic);
        final exit = _segment(
          seconds,
          _exitStart,
          _loopSeconds,
          Curves.easeInCubic,
        );
        final zoomIn = _segment(
          seconds,
          _dashboardEnd,
          _zoomInEnd,
          Curves.easeInOutCubic,
        );
        final zoomOut = _segment(
          seconds,
          _zoomHoldEnd,
          _zoomOutEnd,
          Curves.easeInOutCubic,
        );
        final zoom = zoomIn * (1 - zoomOut);
        final presence = enter * (1 - exit);
        final float = math.sin(seconds * 0.9);

        // The contact shadow widens and drifts with the phone as it pushes in
        // for the analysis close-up, then slides out with it to the right.
        return Positioned(
          left: width * (0.30 - 0.10 * zoom),
          right: width * (0.30 - 0.10 * zoom),
          bottom: height * (0.035 - 0.012 * zoom),
          height: 18 + 12 * zoom,
          child: Transform.translate(
            offset: Offset(width * 0.22 * exit, 5 + float * 2 + 8 * zoom),
            child: Transform.scale(
              scaleX: (1 + float * 0.025) * (1 + 0.45 * zoom),
              child: Opacity(
                opacity: 0.42 * presence * (1 - 0.45 * zoom),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: RadialGradient(
                      colors: [
                        Colors.black.withValues(alpha: 0.42),
                        Colors.black.withValues(alpha: 0.14),
                        Colors.black.withValues(alpha: 0),
                      ],
                      stops: const [0.0, 0.55, 1.0],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Which preview screen is on show, and how far through its beat it is.
  (int, double) _stageAt(double t) {
    final seconds = t * _loopSeconds;
    if (seconds < _cameraStart) {
      // The phone is still flying in; hold the first frame ready.
      return (0, 0);
    }
    if (seconds < _cameraEnd) {
      return (0, _segment(seconds, _cameraStart, _cameraEnd));
    }
    if (seconds < _formEnd) {
      return (1, _segment(seconds, _cameraEnd, _formEnd));
    }
    if (seconds < _sellEnd) {
      return (2, _segment(seconds, _formEnd, _sellEnd));
    }
    if (seconds < _printEnd) {
      return (3, _segment(seconds, _sellEnd, _printEnd));
    }
    if (seconds < _dashboardEnd) {
      return (4, _segment(seconds, _printEnd, _dashboardEnd));
    }
    // Dashboard detail zoom, hold, pull-back and exit all stay on the
    // analysis screen so the numbers are what the cinematic close-up shows.
    return (4, 1);
  }
}

/// A 2D stand-in while Flutter GPU warms up, and a graceful fallback when the
/// platform cannot render the 3D scene at all. It shows the same five screens,
/// so the page never sits on an empty stage.
class _FlatPhone extends StatelessWidget {
  const _FlatPhone({super.key, required this.controller, required this.camera});

  final _PhoneScreenController controller;
  final LiveCameraFeed camera;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stageHeight = constraints.maxHeight * 0.94;
        final byHeight = stageHeight * 0.47;
        final byWidth = constraints.maxWidth * 0.64;
        final width = math.min(byWidth, byHeight);
        final height = width / 0.47;

        return Center(
          child: Container(
            width: width,
            height: height,
            padding: EdgeInsets.all(width * 0.024),
            decoration: BoxDecoration(
              color: const Color(0xFF0B0B10),
              borderRadius: BorderRadius.circular(width * 0.14),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 30,
                  offset: const Offset(0, 18),
                ),
                BoxShadow(
                  color: _Palette.primary.withValues(alpha: 0.16),
                  blurRadius: 46,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(width * 0.115),
              child: FittedBox(
                fit: BoxFit.fill,
                child: _PhoneScreenWidget(
                  controller: controller,
                  camera: camera,
                  width: 430,
                  height: 914,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

double _segment(
  double t,
  double start,
  double end, [
  Curve curve = Curves.linear,
]) {
  final progress = ((t - start) / (end - start)).clamp(0.0, 1.0);
  return curve.transform(progress);
}

/// Controls which mini-screen the phone shows and its internal progress.
class _PhoneScreenController extends ChangeNotifier {
  int _screen = 0;
  double _progress = 0;

  int get screen => _screen;

  double get progress => _progress;

  void updateScreen(int screen, double progress) {
    if (_screen != screen || _progress != progress) {
      _screen = screen;
      _progress = progress;
      notifyListeners();
    }
  }
}

/// The live widget subtree rendered into the phone's display texture.
class _PhoneScreenWidget extends StatelessWidget {
  const _PhoneScreenWidget({
    required this.controller,
    required this.camera,
    required this.width,
    required this.height,
  });

  final _PhoneScreenController controller;
  final LiveCameraFeed camera;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([controller, camera]),
      builder: (context, _) {
        final currentKey = ValueKey<int>(controller.screen);

        return SizedBox(
          width: width,
          height: height,
          child: ColoredBox(
            color: _Palette.page,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 900),
              switchInCurve: Curves.easeInOutCubic,
              switchOutCurve: Curves.easeInOutCubic,
              layoutBuilder: (currentChild, previousChildren) => Stack(
                fit: StackFit.expand,
                children: [...previousChildren, ?currentChild],
              ),
              transitionBuilder: (child, animation) {
                final incoming = child.key == currentKey;
                final curve = CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeInOutCubic,
                );

                if (incoming) {
                  return FadeTransition(
                    opacity: curve,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.055, 0),
                        end: Offset.zero,
                      ).animate(curve),
                      child: child,
                    ),
                  );
                }

                // The outgoing page drifts a little the other way, so the pair
                // reads as one deliberate page change rather than a crossfade.
                return FadeTransition(
                  opacity: curve,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(-0.035, 0),
                      end: Offset.zero,
                    ).animate(curve),
                    child: child,
                  ),
                );
              },
              child: SizedBox.expand(
                key: currentKey,
                child: _screenFor(controller.screen, controller.progress),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _screenFor(int screen, double progress) {
    return switch (screen) {
      0 => _CameraScreen(progress: progress, feed: camera),
      1 => _ProductFormScreen(progress: progress, feed: camera),
      2 => _CheckoutScreen(progress: progress),
      3 => _ReceiptScreen(progress: progress),
      _ => const _DashboardScreen(),
    };
  }
}

// -----------------------------------------------------------------------------
// Shared phone chrome
// -----------------------------------------------------------------------------

class _PhoneStatusBar extends StatelessWidget {
  const _PhoneStatusBar({this.foreground = _Palette.ink});

  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 47,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '9:41',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
                Row(
                  children: [
                    _SignalBars(color: foreground),
                    const SizedBox(width: 6),
                    Icon(Icons.wifi_rounded, size: 12, color: foreground),
                    const SizedBox(width: 5),
                    _Battery(color: foreground),
                  ],
                ),
              ],
            ),
          ),
          // Dynamic-island hardware, drawn as part of the screen chrome.
          Container(
            width: 94,
            height: 26,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1D2330),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.10),
                    width: 0.6,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SignalBars extends StatelessWidget {
  const _SignalBars({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(
        4,
        (i) => Container(
          width: 3,
          height: 4 + i * 2.4,
          margin: const EdgeInsets.only(left: 1),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(0.6),
          ),
        ),
      ),
    );
  }
}

class _Battery extends StatelessWidget {
  const _Battery({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 23,
      height: 11,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: color.withValues(alpha: 0.8), width: 1.1),
      ),
      padding: const EdgeInsets.all(1.4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: 0.72,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(1.1),
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeIndicator extends StatelessWidget {
  const _HomeIndicator({this.color = _Palette.ink});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 20,
      child: Center(
        child: Container(
          width: 116,
          height: 4.6,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({required this.icon, this.iconSize = 17});

  final IconData icon;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: const BoxDecoration(
        color: _Palette.chip,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: iconSize, color: _Palette.ink),
    );
  }
}

class _MiniTopBar extends StatelessWidget {
  const _MiniTopBar({
    required this.title,
    this.trailingIcon,
    this.trailingLabel,
  });

  final String title;
  final IconData? trailingIcon;
  final String? trailingLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      child: Row(
        children: [
          const _CircleButton(icon: Icons.arrow_back_rounded),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _previewText(16, FontWeight.w700, _Palette.ink),
            ),
          ),
          if (trailingLabel != null)
            Text(
              trailingLabel!,
              style: _previewText(12, FontWeight.w600, _Palette.primary),
            ),
          if (trailingIcon != null)
            _CircleButton(icon: trailingIcon!, iconSize: 16),
        ],
      ),
    );
  }
}

class _MiniNav extends StatelessWidget {
  const _MiniNav({this.active = 0});

  final int active;

  static const _items = <(IconData, String)>[
    (Icons.space_dashboard_rounded, 'Home'),
    (Icons.grid_view_rounded, 'Items'),
    (Icons.point_of_sale_rounded, 'Sell'),
    (Icons.insights_rounded, 'Reports'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
      child: Container(
        height: 58,
        decoration: BoxDecoration(
          color: _Palette.surface,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: _Palette.border),
          boxShadow: [
            BoxShadow(
              color: _Palette.ink.withValues(alpha: 0.05),
              blurRadius: 18,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Row(
          children: [
            for (var i = 0; i < _items.length; i++)
              Expanded(
                child: _MiniNavItem(
                  icon: _items[i].$1,
                  label: _items[i].$2,
                  selected: i == active,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MiniNavItem extends StatelessWidget {
  const _MiniNavItem({
    required this.icon,
    required this.label,
    required this.selected,
  });

  final IconData icon;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? _Palette.primary : _Palette.faint;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 34,
          height: 25,
          decoration: BoxDecoration(
            color: selected ? _Palette.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: _previewText(
            8,
            selected ? FontWeight.w700 : FontWeight.w500,
            color,
          ),
        ),
      ],
    );
  }
}

class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.progress,
    required this.child,
    this.offset = 14,
  });

  final double progress;
  final Widget child;
  final double offset;

  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.0);
    return Transform.translate(
      offset: Offset(0, offset * (1 - p)),
      child: Opacity(opacity: p, child: child),
    );
  }
}

/// Staggered entrance: each item settles inside the first ~1.6s of a beat.
double _entrance(double progress, int order) => _segment(
  progress,
  order * 0.038,
  order * 0.038 + 0.15,
  Curves.easeOutCubic,
);

// -----------------------------------------------------------------------------
// 0 — Live camera
// -----------------------------------------------------------------------------

class _CameraScreen extends StatelessWidget {
  const _CameraScreen({required this.progress, required this.feed});

  final double progress;
  final LiveCameraFeed feed;

  @override
  Widget build(BuildContext context) {
    final scan = _segment(progress, 0.04, 0.62, Curves.easeInOutCubic);
    final shutter =
        _segment(progress, 0.63, 0.70, Curves.easeOutCubic) *
        (1 - _segment(progress, 0.70, 0.78, Curves.easeInCubic));
    final flash =
        _segment(progress, 0.70, 0.74, Curves.easeOutCubic) *
        (1 - _segment(progress, 0.75, 0.86, Curves.easeInCubic));

    return Stack(
      fit: StackFit.expand,
      children: [
        _CameraBackdrop(feed: feed, progress: progress),
        // Readability scrims.
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 170,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xB3000000), Color(0x00000000)],
              ),
            ),
          ),
        ),
        const Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          height: 260,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Color(0xD9000000), Color(0x00000000)],
              ),
            ),
          ),
        ),
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _PhoneStatusBar(foreground: Colors.white),
        ),
        Positioned(
          top: 50,
          left: 16,
          right: 16,
          child: Row(
            children: [
              const _GlassCircle(icon: Icons.close_rounded),
              const Spacer(),
              _GlassChip(
                icon: feed.isLive
                    ? Icons.bolt_rounded
                    : Icons.center_focus_strong_rounded,
                label: feed.isLive ? 'Live scan' : 'Scan mode',
                dot: feed.isLive ? _Palette.mint : null,
              ),
              const Spacer(),
              const _GlassCircle(icon: Icons.flash_on_rounded),
            ],
          ),
        ),
        Align(
          alignment: const Alignment(0, -0.08),
          child: _ScanFrame(
            scan: scan,
            status: feed.status,
            captured: progress >= 0.80 && feed.frame != null,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Column(
            children: [
              Text(
                'Scan a product',
                style: _previewText(16, FontWeight.w700, Colors.white),
              ),
              const SizedBox(height: 4),
              Text(
                'Hold the item inside the frame',
                style: _previewText(
                  10,
                  FontWeight.w400,
                  Colors.white.withValues(alpha: 0.66),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  const _GlassCircle(
                    icon: Icons.photo_library_outlined,
                    size: 46,
                  ),
                  _Shutter(pressed: shutter),
                  const _GlassCircle(icon: Icons.bolt_rounded, size: 46),
                ],
              ),
              const SizedBox(height: 6),
              const _HomeIndicator(color: Colors.white),
            ],
          ),
        ),
        if (flash > 0)
          Positioned.fill(
            child: IgnorePointer(
              child: ColoredBox(
                color: Colors.white.withValues(alpha: 0.92 * flash),
              ),
            ),
          ),
      ],
    );
  }
}

class _CameraBackdrop extends StatelessWidget {
  const _CameraBackdrop({required this.feed, required this.progress});

  final LiveCameraFeed feed;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final frame = feed.frame;
    if (frame != null) {
      return RawImage(
        image: frame,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1D1630), Color(0xFF3A2A5C), Color(0xFF151019)],
            ),
          ),
        ),
        Positioned(
          top: -80,
          right: -60,
          child: _Glow(300, const Color(0xFF9C74FF), 0.32),
        ),
        Positioned(
          bottom: -40,
          left: -90,
          child: _Glow(300, const Color(0xFFFF9B71), 0.18),
        ),
        // A deliberately illustrated subject, not a photograph: the preview
        // never pretends a still image is a live camera.
        Align(
          alignment: const Alignment(0, 0.12),
          child: Icon(
            Icons.local_cafe_rounded,
            size: 158,
            color: Colors.white.withValues(alpha: 0.13),
          ),
        ),
        Align(
          alignment: const Alignment(0, 0.12),
          child: Container(
            width: 196,
            height: 196,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 0.9,
                colors: [Color(0x00000000), Color(0x66000000)],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ScanFrame extends StatelessWidget {
  const _ScanFrame({
    required this.scan,
    required this.status,
    required this.captured,
  });

  final double scan;
  final LiveCameraStatus status;
  final bool captured;

  @override
  Widget build(BuildContext context) {
    const width = 228.0;
    const height = 270.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: width,
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0.02),
                        Colors.white.withValues(alpha: 0.06),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _ScanCornersPainter(
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                top: 18 + (height - 36) * scan,
                child: Container(
                  height: 1.6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(
                      colors: [
                        Color(0x009C74FF),
                        Color(0xFFB997FF),
                        Color(0x009C74FF),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF9C74FF).withValues(alpha: 0.55),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
              Center(
                child: Container(
                  width: 108,
                  height: 108,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.30),
                      width: 1.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _GlassChip(
          icon: captured
              ? Icons.check_circle_rounded
              : status == LiveCameraStatus.starting
              ? Icons.hourglass_top_rounded
              : Icons.auto_awesome_rounded,
          label: captured
              ? 'Product captured'
              : switch (status) {
                  LiveCameraStatus.starting => 'Starting camera…',
                  LiveCameraStatus.denied => 'Camera access is off',
                  LiveCameraStatus.unavailable => 'Point at a product',
                  _ => 'Looking for a product',
                },
        ),
      ],
    );
  }
}

class _ScanCornersPainter extends CustomPainter {
  const _ScanCornersPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    const len = 28.0;
    const r = 26.0;

    // Four corner brackets, each an L with a rounded elbow.
    final tl = Path()
      ..moveTo(0, len)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(len, 0);
    final tr = Path()
      ..moveTo(size.width - len, 0)
      ..lineTo(size.width - r, 0)
      ..quadraticBezierTo(size.width, 0, size.width, r)
      ..lineTo(size.width, len);
    final bl = Path()
      ..moveTo(0, size.height - len)
      ..lineTo(0, size.height - r)
      ..quadraticBezierTo(0, size.height, r, size.height)
      ..lineTo(len, size.height);
    final br = Path()
      ..moveTo(size.width - len, size.height)
      ..lineTo(size.width - r, size.height)
      ..quadraticBezierTo(size.width, size.height, size.width, size.height - r)
      ..lineTo(size.width, size.height - len);

    for (final path in [tl, tr, bl, br]) {
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScanCornersPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _Shutter extends StatelessWidget {
  const _Shutter({required this.pressed});

  final double pressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3.4),
      ),
      padding: EdgeInsets.all(5 + 3.5 * pressed),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.35),
              blurRadius: 14,
              spreadRadius: 1,
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassCircle extends StatelessWidget {
  const _GlassCircle({required this.icon, this.size = 34});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Icon(icon, size: size * 0.44, color: Colors.white),
    );
  }
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.icon, required this.label, this.dot});

  final IconData icon;
  final String label;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Icon(icon, size: 12, color: Colors.white.withValues(alpha: 0.9)),
          const SizedBox(width: 5),
          Text(
            label,
            style: _previewText(
              9,
              FontWeight.w600,
              Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 1 — Product details
// -----------------------------------------------------------------------------

class _ProductFormScreen extends StatelessWidget {
  const _ProductFormScreen({required this.progress, required this.feed});

  final double progress;
  final LiveCameraFeed feed;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const _PhoneStatusBar(),
        const _MiniTopBar(title: 'New product', trailingLabel: 'Save'),
        Expanded(
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Reveal(
                  progress: _entrance(progress, 0),
                  child: _CapturedPhoto(feed: feed),
                ),
                const SizedBox(height: 16),
                _Reveal(
                  progress: _entrance(progress, 1),
                  child: Row(
                    children: [
                      Text(
                        'Details',
                        style: _previewText(13, FontWeight.w700, _Palette.ink),
                      ),
                      const Spacer(),
                      Text(
                        'Required',
                        style: _previewText(9, FontWeight.w500, _Palette.faint),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _Reveal(
                  progress: _entrance(progress, 2),
                  child: const _GroupedFields(),
                ),
                const SizedBox(height: 12),
                _Reveal(
                  progress: _entrance(progress, 3),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: _Palette.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: _Palette.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.trending_up_rounded,
                            size: 15,
                            color: _Palette.primary,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            '${_SmartPOSSample.profitLabel} profit per unit',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _previewText(
                              10.5,
                              FontWeight.w600,
                              _Palette.primaryDeep,
                            ),
                          ),
                        ),
                        Text(
                          _SmartPOSSample.marginLabel,
                          style: _previewText(
                            10.5,
                            FontWeight.w700,
                            _Palette.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _Reveal(
                  progress: _entrance(progress, 4),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        gradient: const LinearGradient(
                          colors: _Palette.brandGradient,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _Palette.primary.withValues(alpha: 0.24),
                            blurRadius: 16,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          'Add product',
                          style: _previewText(
                            14,
                            FontWeight.w600,
                            Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const _MiniNav(active: 1),
        const SizedBox(height: 2),
        const _HomeIndicator(),
      ],
    );
  }
}

class _CapturedPhoto extends StatelessWidget {
  const _CapturedPhoto({required this.feed});

  final LiveCameraFeed feed;

  @override
  Widget build(BuildContext context) {
    final frame = feed.frame;
    return Container(
      height: 142,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _Palette.border),
        color: _Palette.chip,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (frame != null)
              RawImage(
                image: frame,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
              )
            else
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFE9DFFF), Color(0xFFF9F3FF)],
                  ),
                ),
              ),
            if (frame == null)
              Center(
                child: Icon(
                  Icons.local_cafe_rounded,
                  size: 58,
                  color: _Palette.primary.withValues(alpha: 0.35),
                ),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x40000000)],
                ),
              ),
            ),
            Positioned(
              left: 10,
              top: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      frame != null
                          ? Icons.check_circle_rounded
                          : Icons.auto_awesome_rounded,
                      size: 12,
                      color: frame != null ? _Palette.mint : _Palette.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      frame != null ? 'Captured' : 'Sample details',
                      style: _previewText(8.5, FontWeight.w700, _Palette.ink),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.38),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.refresh_rounded,
                      size: 11,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Retake',
                      style: _previewText(8.5, FontWeight.w600, Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupedFields extends StatelessWidget {
  const _GroupedFields();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _Palette.border),
      ),
      child: const Column(
        children: [
          _FieldRow(
            icon: Icons.label_outline_rounded,
            label: 'Product name',
            value: _SmartPOSSample.productName,
          ),
          _FieldDivider(),
          _FieldRow(
            icon: Icons.inventory_2_outlined,
            label: 'Stock',
            value: '50',
          ),
          _FieldDivider(),
          _FieldRow(
            icon: Icons.sell_outlined,
            label: 'Selling price',
            value: _SmartPOSSample.priceLabel,
            accent: true,
          ),
          _FieldDivider(),
          _FieldRow(
            icon: Icons.shopping_bag_outlined,
            label: 'Cost price',
            value: _SmartPOSSample.costLabel,
          ),
        ],
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({
    required this.icon,
    required this.label,
    required this.value,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 57,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: _Palette.chip,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 15, color: _Palette.muted),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: _previewText(8.5, FontWeight.w500, _Palette.faint),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _previewText(
                      12.5,
                      FontWeight.w600,
                      accent ? _Palette.primary : _Palette.ink,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 17,
              color: _Palette.faint.withValues(alpha: 0.8),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldDivider extends StatelessWidget {
  const _FieldDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(height: 1, thickness: 1, color: _Palette.border);
  }
}

// -----------------------------------------------------------------------------
// 2 — Checkout
// -----------------------------------------------------------------------------

class _CheckoutScreen extends StatelessWidget {
  const _CheckoutScreen({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const _PhoneStatusBar(),
        const _MiniTopBar(
          title: 'New sale',
          trailingIcon: Icons.center_focus_weak_rounded,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Reveal(
                  progress: _entrance(progress, 0),
                  child: const _SearchPill(),
                ),
                const SizedBox(height: 14),
                _Reveal(
                  progress: _entrance(progress, 1),
                  child: Row(
                    children: [
                      Text(
                        'Popular',
                        style: _previewText(11, FontWeight.w700, _Palette.ink),
                      ),
                      const Spacer(),
                      Text(
                        '50 items',
                        style: _previewText(9, FontWeight.w500, _Palette.faint),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _Reveal(
                  progress: _entrance(progress, 2),
                  child: const _SaleTile(
                    icon: Icons.local_cafe_rounded,
                    name: _SmartPOSSample.productName,
                    price: _SmartPOSSample.priceLabel,
                    quantity: 1,
                    tint: Color(0xFFF1EBFF),
                    iconColor: _Palette.primary,
                  ),
                ),
                const SizedBox(height: 8),
                _Reveal(
                  progress: _entrance(progress, 3),
                  child: const _SaleTile(
                    icon: Icons.bakery_dining_rounded,
                    name: _SmartPOSSample.secondProduct,
                    price: _SmartPOSSample.secondPriceLabel,
                    quantity: 1,
                    tint: Color(0xFFFFF4E5),
                    iconColor: Color(0xFFD97706),
                  ),
                ),
                const Spacer(),
                _Reveal(
                  progress: _segment(progress, 0.18, 0.38, Curves.easeOutCubic),
                  offset: 26,
                  child: const _CurrentSaleCard(),
                ),
              ],
            ),
          ),
        ),
        const _MiniNav(active: 2),
        const SizedBox(height: 2),
        const _HomeIndicator(),
      ],
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _Palette.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 18, color: _Palette.primary),
          const SizedBox(width: 8),
          Text(
            'Search products…',
            style: _previewText(10.5, FontWeight.w400, _Palette.faint),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: _Palette.chip,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.qr_code_scanner_rounded,
                  size: 11,
                  color: _Palette.muted,
                ),
                const SizedBox(width: 3),
                Text(
                  'Scan',
                  style: _previewText(8, FontWeight.w600, _Palette.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SaleTile extends StatelessWidget {
  const _SaleTile({
    required this.icon,
    required this.name,
    required this.price,
    required this.quantity,
    required this.tint,
    required this.iconColor,
  });

  final IconData icon;
  final String name;
  final String price;
  final int quantity;
  final Color tint;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _Palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 22, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _previewText(12, FontWeight.w600, _Palette.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  price,
                  style: _previewText(10.5, FontWeight.w600, _Palette.primary),
                ),
              ],
            ),
          ),
          Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: _Palette.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.remove_rounded,
                  size: 14,
                  color: _Palette.primary,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Text(
                    '$quantity',
                    style: _previewText(11, FontWeight.w700, _Palette.primary),
                  ),
                ),
                const Icon(
                  Icons.add_rounded,
                  size: 14,
                  color: _Palette.primary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrentSaleCard extends StatelessWidget {
  const _CurrentSaleCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      decoration: BoxDecoration(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _Palette.border),
        boxShadow: [
          BoxShadow(
            color: _Palette.ink.withValues(alpha: 0.07),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Current sale',
                style: _previewText(14, FontWeight.w700, _Palette.ink),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _Palette.mintSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '2 items',
                  style: _previewText(8.5, FontWeight.w700, _Palette.mint),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          const _SaleLine(
            label: _SmartPOSSample.productName,
            value: _SmartPOSSample.priceLabel,
          ),
          const _SaleLine(
            label: _SmartPOSSample.secondProduct,
            value: _SmartPOSSample.secondPriceLabel,
          ),
          const SizedBox(height: 8),
          const Divider(height: 1, color: _Palette.border),
          const SizedBox(height: 9),
          Row(
            children: [
              Text(
                'Total',
                style: _previewText(11, FontWeight.w500, _Palette.muted),
              ),
              const Spacer(),
              Text(
                _SmartPOSSample.saleTotalLabel,
                style: _previewText(19, FontWeight.w700, _Palette.ink),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                gradient: const LinearGradient(colors: _Palette.brandGradient),
                boxShadow: [
                  BoxShadow(
                    color: _Palette.primary.withValues(alpha: 0.26),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Charge ${_SmartPOSSample.saleTotalLabel}',
                      style: _previewText(13, FontWeight.w600, Colors.white),
                    ),
                    const SizedBox(width: 7),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SaleLine extends StatelessWidget {
  const _SaleLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _previewText(10.5, FontWeight.w400, _Palette.muted),
            ),
          ),
          Text(value, style: _previewText(10.5, FontWeight.w600, _Palette.ink)),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// 3 — Receipt
// -----------------------------------------------------------------------------

class _ReceiptScreen extends StatelessWidget {
  const _ReceiptScreen({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final printed = progress > 0.42;

    return Column(
      children: [
        const _PhoneStatusBar(),
        const _MiniTopBar(
          title: 'Receipt',
          trailingIcon: Icons.ios_share_rounded,
        ),
        Expanded(
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 10),
            child: Column(
              children: [
                _Reveal(
                  progress: _entrance(progress, 0),
                  child: const _PaymentSuccess(),
                ),
                const SizedBox(height: 16),
                _Reveal(
                  progress: _entrance(progress, 1),
                  child: const _ReceiptCard(),
                ),
                const SizedBox(height: 14),
                _Reveal(
                  progress: _entrance(progress, 2),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        gradient: printed
                            ? null
                            : const LinearGradient(
                                colors: _Palette.brandGradient,
                              ),
                        color: printed ? _Palette.mintSoft : null,
                        border: printed
                            ? Border.all(color: const Color(0xFFBBF7D0))
                            : null,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            printed
                                ? Icons.check_circle_rounded
                                : Icons.print_rounded,
                            size: 18,
                            color: printed ? _Palette.mint : Colors.white,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            printed ? 'Sent to printer' : 'Print receipt',
                            style: _previewText(
                              13,
                              FontWeight.w600,
                              printed ? _Palette.mint : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Share or print again from your sales',
                  style: _previewText(9, FontWeight.w400, _Palette.faint),
                ),
              ],
            ),
          ),
        ),
        const _MiniNav(active: 3),
        const SizedBox(height: 2),
        const _HomeIndicator(),
      ],
    );
  }
}

class _PaymentSuccess extends StatelessWidget {
  const _PaymentSuccess();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 66,
          height: 66,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _Palette.mintSoft,
            border: Border.all(color: const Color(0xFFBBF7D0), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: _Palette.mint.withValues(alpha: 0.16),
                blurRadius: 22,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const Icon(
            Icons.check_rounded,
            size: 32,
            color: _Palette.mint,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Payment received',
          style: _previewText(15, FontWeight.w600, _Palette.muted),
        ),
        const SizedBox(height: 4),
        Text(
          _SmartPOSSample.saleTotalLabel,
          style: _previewText(29, FontWeight.w700, _Palette.ink, height: 1.05),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: _Palette.chip,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            'Cash  ·  Paid',
            style: _previewText(8.5, FontWeight.w600, _Palette.muted),
          ),
        ),
      ],
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  const _ReceiptCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 14),
      decoration: BoxDecoration(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _Palette.border),
        boxShadow: [
          BoxShadow(
            color: _Palette.ink.withValues(alpha: 0.05),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: _Palette.brandGradient,
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.qr_code_scanner_rounded,
                  size: 15,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 9),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Smart POS',
                    style: _previewText(12, FontWeight.w700, _Palette.ink),
                  ),
                  Text(
                    'Receipt  ·  SP-1042',
                    style: _previewText(8, FontWeight.w400, _Palette.faint),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                '9:41',
                style: _previewText(9, FontWeight.w600, _Palette.muted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const _DashedDivider(),
          const SizedBox(height: 10),
          const _SaleLine(
            label: _SmartPOSSample.productName,
            value: _SmartPOSSample.priceLabel,
          ),
          const _SaleLine(
            label: _SmartPOSSample.secondProduct,
            value: _SmartPOSSample.secondPriceLabel,
          ),
          const SizedBox(height: 7),
          const Divider(height: 1, color: _Palette.border),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                'Total',
                style: _previewText(11, FontWeight.w700, _Palette.ink),
              ),
              const Spacer(),
              Text(
                _SmartPOSSample.saleTotalLabel,
                style: _previewText(15, FontWeight.w700, _Palette.primary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const _DashedDivider(),
          const SizedBox(height: 12),
          const SizedBox(
            height: 42,
            child: CustomPaint(painter: _BarcodePainter()),
          ),
          const SizedBox(height: 6),
          Text(
            'SP-1042  ·  09 Dec 2026  ·  09:41',
            style: _previewText(7.5, FontWeight.w400, _Palette.faint),
          ),
          const SizedBox(height: 3),
          Text(
            'Thank you for shopping with us',
            style: _previewText(8, FontWeight.w500, _Palette.muted),
          ),
        ],
      ),
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(painter: _DashedLinePainter()),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _Palette.borderStrong
      ..strokeWidth = 1;
    const dash = 4.0;
    const gap = 4.0;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(
        Offset(x, 0.5),
        Offset(math.min(x + dash, size.width), 0.5),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BarcodePainter extends CustomPainter {
  const _BarcodePainter();

  static const _pattern = [
    2,
    1,
    1,
    3,
    1,
    2,
    2,
    1,
    1,
    1,
    3,
    2,
    1,
    1,
    2,
    3,
    1,
    2,
    1,
    1,
    2,
    1,
    3,
    1,
    2,
    1,
    1,
    2,
    3,
    1,
    2,
    2,
    1,
    1,
    3,
    1,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = _Palette.ink;
    final total = _pattern.fold<double>(0, (sum, v) => sum + v);
    final unit = size.width / total;
    var x = 0.0;
    for (var i = 0; i < _pattern.length; i++) {
      final width = _pattern[i] * unit;
      if (i.isEven) {
        canvas.drawRect(Rect.fromLTWH(x, 0, width * 0.62, size.height), paint);
      }
      x += width;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// -----------------------------------------------------------------------------
// 4 — Dashboard
// -----------------------------------------------------------------------------

class _DashboardScreen extends StatelessWidget {
  const _DashboardScreen();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const _PhoneStatusBar(),
        Expanded(
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _DashboardHeader(),
                const SizedBox(height: 14),
                const _SalesHero(),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      'Overview',
                      style: _previewText(12, FontWeight.w700, _Palette.ink),
                    ),
                    const Spacer(),
                    Text(
                      'Today',
                      style: _previewText(9, FontWeight.w500, _Palette.faint),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Row(
                  children: [
                    Expanded(
                      child: _KpiCard(
                        label: 'Orders',
                        value: '2',
                        icon: Icons.receipt_long_rounded,
                        color: _Palette.primary,
                        tint: _Palette.primarySoft,
                      ),
                    ),
                    SizedBox(width: 9),
                    Expanded(
                      child: _KpiCard(
                        label: 'Items sold',
                        value: '2',
                        icon: Icons.shopping_bag_rounded,
                        color: Color(0xFF0284C7),
                        tint: Color(0xFFE0F2FE),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                const Row(
                  children: [
                    Expanded(
                      child: _KpiCard(
                        label: 'Low stock',
                        value: '4',
                        icon: Icons.warning_amber_rounded,
                        color: _Palette.amber,
                        tint: Color(0xFFFEF3C7),
                      ),
                    ),
                    SizedBox(width: 9),
                    Expanded(
                      child: _KpiCard(
                        label: 'Products',
                        value: '24',
                        icon: Icons.inventory_2_rounded,
                        color: _Palette.mint,
                        tint: _Palette.mintSoft,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Recent sales',
                  style: _previewText(12, FontWeight.w700, _Palette.ink),
                ),
                const SizedBox(height: 8),
                const _RecentRow(
                  name: _SmartPOSSample.productName,
                  meta: '1 item  ·  09:41',
                  value: _SmartPOSSample.priceLabel,
                ),
                const SizedBox(height: 7),
                const _RecentRow(
                  name: _SmartPOSSample.secondProduct,
                  meta: '1 item  ·  09:38',
                  value: _SmartPOSSample.secondPriceLabel,
                ),
              ],
            ),
          ),
        ),
        const _MiniNav(active: 0),
        const SizedBox(height: 2),
        const _HomeIndicator(),
      ],
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Good morning',
                style: _previewText(9, FontWeight.w500, _Palette.faint),
              ),
              const SizedBox(height: 1),
              Text(
                'Morning Brew',
                style: _previewText(18, FontWeight.w700, _Palette.ink),
              ),
            ],
          ),
          const Spacer(),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _Palette.brandGradient,
              ),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Center(
              child: Text(
                'MB',
                style: _previewText(11, FontWeight.w700, Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SalesHero extends StatelessWidget {
  const _SalesHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _Palette.heroGradient,
        ),
        boxShadow: [
          BoxShadow(
            color: _Palette.primary.withValues(alpha: 0.30),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -30,
            top: -40,
            child: _Glow(150, Colors.white, 0.10),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Today’s sales',
                    style: _previewText(
                      9.5,
                      FontWeight.w500,
                      Colors.white.withValues(alpha: 0.72),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '+12.4%',
                      style: _previewText(8.5, FontWeight.w700, Colors.white),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                _SmartPOSSample.saleTotalLabel,
                style: _previewText(
                  28,
                  FontWeight.w700,
                  Colors.white,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 12),
              const SizedBox(
                height: 48,
                child: CustomPaint(
                  size: Size(double.infinity, 48),
                  painter: _SparkBarsPainter(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SparkBarsPainter extends CustomPainter {
  const _SparkBarsPainter();

  static const _heights = [0.34, 0.52, 0.42, 0.68, 0.56, 0.78, 1.0];

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 8.0;
    final barWidth =
        (size.width - gap * (_heights.length - 1)) / _heights.length;
    for (var i = 0; i < _heights.length; i++) {
      final left = i * (barWidth + gap);
      final height = size.height * _heights[i];
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, size.height - height, barWidth, height),
        const Radius.circular(4),
      );
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(
              alpha: i == _heights.length - 1 ? 0.95 : 0.42,
            ),
            Colors.white.withValues(alpha: 0.12),
          ],
        ).createShader(rect.outerRect);
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.tint,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _Palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: _previewText(16, FontWeight.w700, _Palette.ink),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _previewText(8.5, FontWeight.w500, _Palette.faint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({
    required this.name,
    required this.meta,
    required this.value,
  });

  final String name;
  final String meta;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _Palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _Palette.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.receipt_long_rounded,
              size: 16,
              color: _Palette.primary,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _previewText(10.5, FontWeight.w600, _Palette.ink),
                ),
                Text(
                  meta,
                  style: _previewText(8, FontWeight.w400, _Palette.faint),
                ),
              ],
            ),
          ),
          Text(value, style: _previewText(10.5, FontWeight.w700, _Palette.ink)),
        ],
      ),
    );
  }
}

TextStyle _previewText(
  double size,
  FontWeight weight,
  Color color, {
  double? height,
  double? letterSpacing,
}) {
  return GoogleFonts.poppins(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height ?? 1.25,
    letterSpacing: letterSpacing,
  );
}
