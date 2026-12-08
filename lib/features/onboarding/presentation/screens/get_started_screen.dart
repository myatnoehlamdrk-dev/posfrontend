import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_scene/scene.dart' as scene;
import 'package:flutter_scene/gpu.dart' as gpu;
import 'package:posfrontend/features/auth/presentation/screens/login_screen.dart';
import 'package:vector_math/vector_math.dart' as vm;

/// Fixed brand colours for the welcome screen.
///
/// Deliberately not read from the app theme: the page is a piece of brand
/// artwork and must look identical in light and dark mode. The values match the
/// app's real tokens so the preview phone reads as the same product.
class _Palette {
  static const page = Color(0xFFFCFBFE);
  static const ink = Color(0xFF111827);
  static const muted = Color(0xFF6A7078);
  static const primary = Color(0xFF7952DB);
  static const selection = Color(0xFFF5F0FF);
  static const border = Color(0xFFE5E7EB);
  static const surface = Color(0xFFFFFFFF);
  static const scaffold = Color(0xFFF3F4F6);
  static const successFg = Color(0xFF15803D);
  static const warningFg = Color(0xFFB45309);
  static const dangerFg = Color(0xFFB91C1C);
}

/// One fixed, internally consistent SmartPOS sample used throughout the
/// onboarding preview (not live shop data).
class _SmartPOSSample {
  static const productName = 'Iced Latte';
  static const price = 4500;
  static const cost = 2700;
  static const stock = 50;

  static const priceLabel = 'MMK 4,500';
  static const profitLabel = 'MMK 1,800';
  static const marginLabel = '40.0%';
}

/// First screen for a signed-out visitor: an animated preview of the product,
/// one promotional message, and one clear call to action.
class GetStartedScreen extends StatelessWidget {
  const GetStartedScreen({super.key});

  /// The button leads to the app's own login. There is no backend behind a
  /// "create account" flow here, so the login screen is the honest next step.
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
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 700;
              final headlineSize = (constraints.maxWidth * 0.078).clamp(
                24.0,
                30.0,
              );

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 4),
                        child: Text(
                          'SmartPOS',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            color: _Palette.ink,
                          ),
                        ),
                      ),
                      // The device owns every pixel the copy does not need, so
                      // the screen scales without scrolling.
                      Expanded(
                        child: ClipRect(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 380),
                              child: const _AnimatedPhone(),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          0,
                          24,
                          compact ? 8 : 14,
                        ),
                        child: Column(
                          children: [
                            // Scaled as a whole so the copy stays exactly two
                            // lines on every device instead of wrapping to a
                            // third.
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Everything You Need To Run\n'
                                'Right In One Place!',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontSize: headlineSize,
                                  height: 1.12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.8,
                                  color: _Palette.ink,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Ring up customers faster and keep track of '
                              'your stock with ease.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                height: 1.5,
                                color: _Palette.muted,
                              ),
                            ),
                            SizedBox(height: compact ? 18 : 24),
                            SizedBox(
                              width: double.infinity,
                              height: compact ? 56 : 62,
                              child: FilledButton(
                                onPressed: () => _goToLogin(context),
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF111114),
                                  foregroundColor: Colors.white,
                                  shape: const StadiumBorder(),
                                  textStyle: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                child: const Text('Get Started'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Animation driver (3D phone with flutter_scene)
// -----------------------------------------------------------------------------

/// Drives the welcome preview using a real GPU-rendered 3D phone model.
///
/// The sequence is one controller loop so every stage stays in sync:
///
///   initial coffee → product entry → checkout → invoice → dashboard →
///   push / cover back to the initial coffee screen
///
/// The GLB model is loaded via `flutter_scene` and rendered with Impeller
/// (Vulkan on Android; GLES fallback). The phone's screen is a live Flutter
/// widget subtree bound to the `Front_Screen` mesh via `WidgetComponent.bindOnly`.
class _AnimatedPhone extends StatefulWidget {
  const _AnimatedPhone();

  @override
  State<_AnimatedPhone> createState() => _AnimatedPhoneState();
}

class _AnimatedPhoneState extends State<_AnimatedPhone>
    with SingleTickerProviderStateMixin {
  // Five states, each with a two-second readable hold before transitioning.
  // The last dashboard beat returns straight to the initial coffee screen;
  // nothing travels through empty white space.
  static const _screenSeconds = 2.0;
  static const _screenCount = 5;
  static const _cameraEnd = _screenSeconds;
  static const _formEnd = _cameraEnd + _screenSeconds;
  static const _sellEnd = _formEnd + _screenSeconds;
  static const _printEnd = _sellEnd + _screenSeconds;
  static const _dashboardEnd = _printEnd + _screenSeconds;

  // A restrained dashboard push-in, fully reset before the seamless loop.
  // Wait for incoming push/cover to finish before zooming; no other motion
  // runs during either zoom phase.
  static const _screenTransitionSeconds = 0.6;
  static const _zoomInStart = _printEnd + _screenTransitionSeconds;
  static const _zoomInEnd = _zoomInStart + 0.45;
  static const _zoomOutStart = _dashboardEnd - 0.55;
  static const _zoomOutEnd = _dashboardEnd - 0.2;

  static const _phoneAsset = 'assets/phone3d/iphone_18_pro_max_black.glb';
  static const _restHeight = 1.0;
  // Permanent frame sizing, not an animated zoom.
  static const _phoneScale = 1.1;
  static const _phoneRevealSeconds = 1.8;
  static const _phoneExitSeconds = 1.2;
  static const _phoneTravel = 1.5;
  static const _phoneRevealDuration = Duration(milliseconds: 1800);

  // Physical-phone exit happens after analysis has fully zoomed back out.
  static const _loopSeconds = _screenSeconds * _screenCount + _phoneExitSeconds;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_loopSeconds * 1000).round()),
  );

  // 3D scene state
  late final scene.Scene _scene;
  final _screenController = _PhoneScreenController();
  scene.Node? _phoneRoot;
  scene.WidgetComponent? _screenWidgetComponent;
  scene.PerspectiveCamera? _camera;
  bool _sceneCreated = false;
  bool _sceneReady = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onAnimationTick);
    _initializeScene();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _controller.stop();
      _screenController.updateScreen(4, 1);
      _phoneRoot?.position = vm.Vector3.zero();
      _phoneRoot?.scale = vm.Vector3.all(_phoneScale);
    } else if (_sceneReady && !_controller.isAnimating) {
      _controller.repeat();
    }
  }

  bool _zoomActiveAt(double seconds) {
    if (seconds < _printEnd || seconds >= _dashboardEnd) return false;
    return (seconds > _zoomInStart && seconds < _zoomInEnd) ||
        (seconds > _zoomOutStart && seconds < _zoomOutEnd);
  }

  /// Horizontal physical-phone travel. Every loop re-enters from the right,
  /// holds centered while its screens play, and leaves to the left.
  double _phoneXForSeconds(double seconds) {
    if (_zoomActiveAt(seconds)) return 0;
    final revealIn = _segment(
      seconds,
      0,
      _phoneRevealSeconds,
      Curves.easeOutCubic,
    );
    final revealOut = _segment(
      seconds,
      _loopSeconds - _phoneExitSeconds,
      _loopSeconds,
      Curves.easeInCubic,
    );
    return _phoneTravel * (1 - revealIn) - _phoneTravel * revealOut;
  }

  void _onAnimationTick() {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) return;

    final seconds = _controller.value * _loopSeconds;
    // The only animated zoom belongs to the analysis screen. Every earlier
    // screen remains at resting scale, and analysis resets before the loop.
    final onAnalysisScreen = seconds >= _printEnd && seconds < _dashboardEnd;
    final zoomUp = onAnalysisScreen
        ? _segment(seconds, _zoomInStart, _zoomInEnd, Curves.easeInOutCubic)
        : 0.0;
    final zoomDown = onAnalysisScreen
        ? _segment(seconds, _zoomOutStart, _zoomOutEnd, Curves.easeInOutCubic)
        : 0.0;
    final zoom = onAnalysisScreen ? 1 + 0.55 * zoomUp * (1 - zoomDown) : 1.0;

    final (screen, progress) = _stageAt(_controller.value);
    _screenController.updateScreen(screen, progress);

    // Physical phone travels in from right / out left. Only the analysis
    // screen applies extra zoom; all other screens retain resting scale.
    final phoneRoot = _phoneRoot;
    if (phoneRoot != null) {
      phoneRoot.position = vm.Vector3(_phoneXForSeconds(seconds), 0, 0);
      phoneRoot.scale = vm.Vector3.all(_phoneScale * zoom);
    }
  }

  Future<void> _initializeScene() async {
    try {
      // Flutter GPU static resources (shader bundle, etc.) must be ready first.
      await scene.Scene.initializeStaticResources();
      if (!mounted) return;

      _scene = scene.Scene();
      _sceneCreated = true;

      // The downloaded iPhone 18 Pro Max, front screen bound to live Flutter UI.
      final phoneNode = await scene.Node.fromGlbAsset(_phoneAsset);
      if (!mounted) {
        _scene.dispose();
        _sceneCreated = false;
        return;
      }

      // Measure the model's own space, then scale it to a unit-height phone
      // centered on the origin. (Raw model: ~0.16 units tall, Y-up, faces +Z;
      // the importer applies its handedness flip.)
      final naturalBounds = phoneNode.combinedWorldBounds;
      var naturalCenter = vm.Vector3.zero();
      var naturalSize = vm.Vector3(0.08, _restHeight, 0.01);
      if (naturalBounds != null) {
        naturalCenter = naturalBounds.center;
        naturalSize = naturalBounds.max - naturalBounds.min;
      }

      final naturalHeight = naturalSize.y.abs() > 1e-6
          ? naturalSize.y.abs()
          : _restHeight;
      final unitScale = _restHeight / naturalHeight;

      // Inner pivot: recenter + unit scale. Outer root: centered scale + zoom.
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

      // Camera framed once on the resting phone. It stays fixed so the phone's
      // own centered scale + zoom are not cancelled by re-framing.
      final halfWidth = (naturalSize.x * unitScale) / 2;
      final halfDepth = (naturalSize.z * unitScale) / 2;
      final restBounds = vm.Aabb3.minMax(
        vm.Vector3(-halfWidth, -_restHeight / 2, -halfDepth),
        vm.Vector3(halfWidth, _restHeight / 2, halfDepth),
      );
      _camera = scene.PerspectiveCamera.framing(
        restBounds,
        direction: vm.Vector3(0, 0, -1), // model faces -Z after import
        up: vm.Vector3(0, 1, 0),
        margin: 1.12,
        fovRadiansY: 30 * vm.degrees2Radians,
      );

      final reduceMotion =
          MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      _controller.stop();
      _controller.reset();
      _screenController.updateScreen(0, 0);

      if (reduceMotion) {
        _screenController.updateScreen(4, 1);
        _phoneRoot?.position = vm.Vector3.zero();
        _phoneRoot?.scale = vm.Vector3.all(_phoneScale);
      } else {
        _controller.repeat();
      }

      setState(() => _sceneReady = true);
    } catch (error, stackTrace) {
      debugPrint('GetStartedScreen 3D preview failed to load: $error');
      debugPrint('$stackTrace');
    }
  }

  void _attachScreenWidget(scene.Node modelRoot) {
    // The GLB's front display mesh. Content on it is a live Flutter subtree.
    scene.Node? screenNode = modelRoot.getChildByName('Front_Screen');
    if (screenNode == null) {
      // Fall back: any mesh whose name or material names a screen.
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

    // Match the rendered widget's aspect ratio to the display mesh.
    var aspect = 0.46; // iPhone Pro Max display
    final screenBounds = screenNode.combinedWorldBounds;
    if (screenBounds != null) {
      final size = screenBounds.max - screenBounds.min;
      if (size.x > 1e-6 && size.y > 1e-6) {
        aspect = size.x / size.y;
      }
    }

    const screenWidth = 430.0;
    final screenHeight = screenWidth / aspect;

    // Bind-only: capture the Flutter widget to a GPU texture; assign it to
    // this mesh's emissive slot so the screen reads as display-referred UI,
    // unaffected by the phone body's lighting. Base color goes black.
    _screenWidgetComponent = scene.WidgetComponent.bindOnly(
      child: _PhoneScreenWidget(
        controller: _screenController,
        width: screenWidth,
        height: screenHeight,
      ),
      size: Size(screenWidth, screenHeight),
      pixelRatio: 2.0,
      update: scene.WidgetUpdatePolicy.everyFrame,
      bind: (gpu.Texture texture) {
        final primitive = screenNode!.mesh!.primitives.first;
        final material = primitive.material;
        if (material is scene.PhysicallyBasedMaterial) {
          material.emissiveTexture = scene.GpuTextureSource(texture);
          material.emissiveFactor = vm.Vector4(1, 1, 1, 1);
          material.baseColorFactor = vm.Vector4(0, 0, 0, 1);
          // Front_Panel shares Front_Screen's plane; win deterministically.
          material.depthLayer = 1;
          material.depthBias = 0.001;
        }
      },
    );

    screenNode.addComponent(_screenWidgetComponent!);
  }

  @override
  void dispose() {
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
    // Users who ask the system to reduce motion get a still dashboard instead
    // of the looping preview. The phone itself is still real GPU 3D.
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    if (!_sceneReady) {
      return const SizedBox.expand();
    }

    if (reduceMotion) _controller.stop();

    final sceneView = scene.SceneView(
      _scene,
      camera: _camera!,
      // Transparent background; white page shows through.
      // Warm up first frames so shader/pipeline compilation doesn't stall.
      warmUp: true,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: 48,
          right: 48,
          bottom: 8,
          height: 24,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final phoneX = _phoneXForSeconds(
                _controller.value * _loopSeconds,
              );
              final presence = reduceMotion
                  ? 1.0
                  : (1 - phoneX.abs() / _phoneTravel).clamp(0.0, 1.0);
              return Opacity(opacity: presence, child: child);
            },
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.20),
                    blurRadius: 36,
                    spreadRadius: 1,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: reduceMotion ? Duration.zero : _phoneRevealDuration,
            // A slow, smooth cinematic reveal rather than an instant cut-in.
            curve: Curves.easeInOutCubic,
            builder: (context, value, child) {
              final p = value.clamp(0.0, 1.0);
              return Opacity(opacity: p, child: child);
            },
            child: sceneView,
          ),
        ),
      ],
    );
  }

  /// Which preview screen is on show, and how far through its own beat it is.
  (int, double) _stageAt(double t) {
    final seconds = t * _loopSeconds;
    if (seconds < _cameraEnd) {
      return (0, _segment(seconds, 0, _cameraEnd));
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
    return (0, 0); // Return straight to the initial coffee screen.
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

enum _ScreenTransition { push, cover }

_ScreenTransition _transitionFor(int screen) {
  return screen.isOdd ? _ScreenTransition.push : _ScreenTransition.cover;
}

/// The live widget subtree that renders inside the phone's screen texture.
class _PhoneScreenWidget extends StatelessWidget {
  const _PhoneScreenWidget({
    required this.controller,
    required this.width,
    required this.height,
  });

  final _PhoneScreenController controller;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final currentKey = ValueKey<int>(controller.screen);
        final transition = _transitionFor(controller.screen);

        return SizedBox(
          width: width,
          height: height,
          child: ColoredBox(
            // Every frame has an opaque app-light background. Screen motion
            // can reveal this surface, but never the phone's black material.
            color: _Palette.scaffold,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 600),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              // Alternate push and cover transitions between opaque screens.
              // There is no black flash or travel through empty white space.
              transitionBuilder: (child, animation) {
                final isIncoming = child.key == currentKey;

                if (transition == _ScreenTransition.cover) {
                  if (!isIncoming) return child;
                  return SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(1, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  );
                }

                // Push: incoming enters from the right (+1 → 0); outgoing
                // leaves to the left (0 → -1). Both move in one direction.
                return SlideTransition(
                  position: Tween<Offset>(
                    begin: isIncoming ? const Offset(1, 0) : Offset.zero,
                    end: isIncoming ? Offset.zero : const Offset(-1, 0),
                  ).animate(animation),
                  child: child,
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
      0 => _CameraScreen(progress: progress),
      1 => _ProductFormScreen(progress: progress),
      2 => _SellingScreen(progress: progress),
      3 => _PrintScreen(progress: progress),
      // Analysis content is fully present; phone zoom is the only motion.
      _ => const _DashboardPreviewScreen(progress: 1),
    };
  }
}

// -----------------------------------------------------------------------------
// Shared phone chrome (status bar, nav bar) — drawn as Flutter widgets
// inside the captured screen texture.
// -----------------------------------------------------------------------------

class _MiniTopBar extends StatelessWidget {
  const _MiniTopBar({required this.title, this.trailing});

  final String title;
  final IconData? trailing;

  @override
  Widget build(BuildContext context) {
    const color = _Palette.ink;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
      child: Row(
        children: [
          const _RoundIcon(icon: Icons.arrow_back_rounded),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _poppins(11, FontWeight.w600, color),
            ),
          ),
          if (trailing != null) _RoundIcon(icon: trailing!),
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: _Palette.scaffold,
      ),
      child: Icon(icon, size: 13, color: _Palette.ink),
    );
  }
}

class _PhoneStatusBar extends StatelessWidget {
  const _PhoneStatusBar({this.light = false});

  final bool light;

  @override
  Widget build(BuildContext context) {
    final color = light ? Colors.white : _Palette.ink;
    return SizedBox(
      height: 34,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '9:41',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            Row(
              children: [
                _signalBars(color),
                const SizedBox(width: 5),
                _battery(color),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _signalBars(Color c) => Row(
    children: List.generate(
      4,
      (i) => Container(
        width: 3,
        height: 4 + i * 2.5,
        margin: const EdgeInsets.only(left: 1, bottom: 1),
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(0.5),
        ),
      ),
    ),
  );

  Widget _battery(Color c) => Container(
    width: 24,
    height: 11,
    decoration: BoxDecoration(
      border: Border.all(color: c, width: 1.2),
      borderRadius: BorderRadius.circular(3),
    ),
    child: Align(
      alignment: Alignment.centerRight,
      child: Container(
        width: 11,
        height: 7,
        margin: const EdgeInsets.only(right: 2),
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    ),
  );
}

class _PhoneNavBar extends StatelessWidget {
  const _PhoneNavBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      decoration: const BoxDecoration(
        color: _Palette.surface,
        border: Border(top: BorderSide(color: _Palette.border)),
      ),
      child: const Row(
        children: [
          _NavItem(icon: Icons.home_rounded, label: 'Home', selected: true),
          _NavItem(icon: Icons.inventory_2_rounded, label: 'Products'),
          _NavItem(icon: Icons.point_of_sale_rounded, label: 'Sales'),
          _NavItem(icon: Icons.bar_chart_rounded, label: 'Reports'),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? _Palette.primary : _Palette.muted;
    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(height: 2),
          Text(
            label,
            style: _poppins(
              6.5,
              selected ? FontWeight.w700 : FontWeight.w500,
              color,
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Mini-screen content (same as before, now rendered into the 3D phone screen)
// -----------------------------------------------------------------------------

class _CameraScreen extends StatelessWidget {
  const _CameraScreen({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    // A shutter press at the middle of the camera beat. This animates only the
    // shutter itself; it does not zoom the phone or camera scene.
    final shutterPress =
        _segment(progress, 0.40, 0.50, Curves.easeOutCubic) *
        (1 - _segment(progress, 0.50, 0.62, Curves.easeInCubic));

    return Stack(
      fit: StackFit.expand,
      children: [
        // Keep an actual app-light surface underneath while content animates in.
        const ColoredBox(color: _Palette.scaffold),
        // Live camera scene: the coffee-shop product fills the viewfinder;
        // shooting it simply advances to product entry, with no early zoom.
        Semantics(
          label: 'Camera view ready to capture ${_SmartPOSSample.productName}',
          child: Image.asset(
            'assets/capi.jpg',
            fit: BoxFit.cover,
            cacheWidth: 800,
            cacheHeight: 1200,
          ),
        ),
        Center(
          child: Opacity(
            opacity: (progress * 2).clamp(0.0, 1.0),
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.9),
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        // Top bar
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _PhoneStatusBar(light: true),
        ),
        // Shutter button
        Positioned(
          bottom: 50,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
              child: Container(
                margin: EdgeInsets.all(4 + 3 * shutterPress),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProductFormScreen extends StatelessWidget {
  const _ProductFormScreen({required this.progress});
  final double progress;

  // Finish all entrance motion early in each two-second beat, then hold the
  // completed screen still so people have time to read it.
  double _reveal(double start) => _segment(
    progress,
    start * 0.35,
    (start + 0.16) * 0.35,
    Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _PhoneStatusBar(),
        _MiniTopBar(
          title: 'Quick Add Product',
          trailing: Icons.more_horiz_rounded,
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Reveal(
                  progress: _reveal(0.0),
                  child: const _ProductImageCaptured(),
                ),
                const SizedBox(height: 14),
                _Reveal(
                  progress: _reveal(0.08),
                  child: Text(
                    'Basic Info',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _Palette.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _Reveal(
                  progress: _reveal(0.16),
                  child: _MockField(
                    label: 'Product Name',
                    value: _SmartPOSSample.productName,
                    req: true,
                  ),
                ),
                const SizedBox(height: 12),
                _Reveal(
                  progress: _reveal(0.24),
                  child: _MockField(
                    label: 'Stock',
                    value: _SmartPOSSample.stock.toString(),
                    req: true,
                    number: true,
                  ),
                ),
                const SizedBox(height: 12),
                _Reveal(
                  progress: _reveal(0.32),
                  child: _MockField(
                    label: 'Price',
                    value: _SmartPOSSample.price.toString(),
                    req: true,
                    number: true,
                    prefix: 'MMK',
                    hint: 'e.g. 4500',
                  ),
                ),
                const SizedBox(height: 12),
                _Reveal(
                  progress: _reveal(0.40),
                  child: _MockField(
                    label: 'Cost Price',
                    value: _SmartPOSSample.cost.toString(),
                    number: true,
                    prefix: 'MMK',
                    hint: 'e.g. 2700',
                  ),
                ),
                const SizedBox(height: 10),
                _Reveal(
                  progress: _reveal(0.50),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.trending_up,
                        size: 14,
                        color: _Palette.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Profit per unit: ${_SmartPOSSample.profitLabel} '
                          '(${_SmartPOSSample.marginLabel})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _Palette.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _Reveal(
                  progress: _reveal(0.62),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      onPressed: null,
                      style: FilledButton.styleFrom(
                        backgroundColor: _Palette.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Add Product',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        _PhoneNavBar(),
      ],
    );
  }
}

class _ProductImageCaptured extends StatelessWidget {
  const _ProductImageCaptured();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 128,
      decoration: BoxDecoration(
        color: _Palette.scaffold,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _Palette.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Image.asset(
          'assets/capi.jpg',
          fit: BoxFit.cover,
          cacheWidth: 800,
          cacheHeight: 1200,
        ),
      ),
    );
  }
}

class _MockField extends StatelessWidget {
  const _MockField({
    required this.label,
    required this.value,
    this.req = false,
    this.number = false,
    this.prefix,
    this.hint,
  });

  final String label;
  final String value;
  final bool req;
  final bool number;
  final String? prefix;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: _Palette.muted,
              ),
            ),
            if (req)
              Text(
                ' *',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: _Palette.dangerFg,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: _Palette.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _Palette.border),
          ),
          child: Row(
            children: [
              if (prefix != null) ...[
                Text(
                  prefix!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: _Palette.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(fontSize: 13, color: _Palette.ink),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Reveal extends StatelessWidget {
  const _Reveal({required this.progress, required this.child});
  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = progress.clamp(0.0, 1.0);
    return Transform.translate(
      offset: Offset(0, 10 * (1 - p)),
      child: Opacity(opacity: p, child: child),
    );
  }
}

class _SellingScreen extends StatelessWidget {
  const _SellingScreen({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    final cartIn = _segment(progress, 0.05, 0.25, Curves.easeOutCubic);
    final itemIn = _segment(progress, 0.0, 0.12, Curves.easeOutCubic);
    final checkout = _segment(progress, 0.25, 0.4, Curves.easeOutCubic);

    return Column(
      children: [
        _PhoneStatusBar(),
        _MiniTopBar(title: 'Quick Sale', trailing: Icons.search_rounded),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _MockSearchField(),
                const SizedBox(height: 12),
                _Reveal(
                  progress: itemIn,
                  child: _SaleProductTile(
                    name: _SmartPOSSample.productName,
                    price: _SmartPOSSample.priceLabel,
                    stockLabel: '${_SmartPOSSample.stock} in stock',
                    qtyInCart: 1,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Transform.translate(
                    offset: Offset(0, 24 * (1 - cartIn)),
                    child: Opacity(
                      opacity: cartIn,
                      child: _CurrentSaleCard(checkout: checkout),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        _PhoneNavBar(),
      ],
    );
  }
}

class _MockSearchField extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: _Palette.scaffold,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _Palette.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.search, color: _Palette.primary, size: 20),
          const SizedBox(width: 8),
          Text(
            'Search products...',
            style: GoogleFonts.poppins(fontSize: 12, color: _Palette.muted),
          ),
        ],
      ),
    );
  }
}

class _SaleProductTile extends StatelessWidget {
  const _SaleProductTile({
    required this.name,
    required this.price,
    required this.stockLabel,
    required this.qtyInCart,
  });

  final String name;
  final String price;
  final String stockLabel;
  final int qtyInCart;

  @override
  Widget build(BuildContext context) {
    final inCart = qtyInCart > 0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: inCart ? _Palette.selection : _Palette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: inCart ? _Palette.primary : _Palette.border,
          width: inCart ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _Palette.selection,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.local_cafe,
              color: _Palette.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _Palette.ink,
                  ),
                ),
                Text(
                  price,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: _Palette.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  stockLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: _Palette.muted,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _Palette.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.check, color: Colors.white, size: 18),
          ),
          if (inCart) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: _Palette.primary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '×$qtyInCart',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CurrentSaleCard extends StatelessWidget {
  const _CurrentSaleCard({required this.checkout});
  final double checkout;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _Palette.border),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Current Sale',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _Palette.ink,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _Palette.selection,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '1 item',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: _Palette.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SaleLine(
              label: _SmartPOSSample.productName,
              value: '1 × ${_SmartPOSSample.priceLabel}',
            ),
            _SaleLine(
              label: 'Item total',
              value: _SmartPOSSample.priceLabel,
              strong: true,
            ),
            const Divider(height: 18),
            _SaleLine(label: 'Subtotal', value: _SmartPOSSample.priceLabel),
            _SaleLine(label: 'Discount', value: 'MMK 0'),
            _SaleLine(label: 'Payment Method', value: 'Cash'),
            _SaleLine(label: 'Customer (optional)', value: 'Customer'),
            const SizedBox(height: 10),
            _SaleLine(
              label: 'Total',
              value: _SmartPOSSample.priceLabel,
              strong: true,
              large: true,
            ),
            const SizedBox(height: 12),
            Opacity(
              opacity: checkout,
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton(
                  onPressed: null,
                  style: FilledButton.styleFrom(
                    backgroundColor: _Palette.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Complete Sale',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SaleLine extends StatelessWidget {
  const _SaleLine({
    required this.label,
    required this.value,
    this.strong = false,
    this.large = false,
  });

  final String label;
  final String value;
  final bool strong;
  final bool large;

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
              style: GoogleFonts.poppins(
                fontSize: large ? 13 : 11,
                fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
                color: strong ? _Palette.ink : _Palette.muted,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: GoogleFonts.poppins(
                fontSize: large ? 14 : 11,
                fontWeight: strong || large ? FontWeight.w700 : FontWeight.w500,
                color: strong || large ? _Palette.primary : _Palette.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrintScreen extends StatelessWidget {
  const _PrintScreen({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    final printPressed = progress > 0.35;

    return Column(
      children: [
        const _PhoneStatusBar(),
        const _MiniTopBar(
          title: 'Invoice Preview',
          trailing: Icons.print_rounded,
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _Palette.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _Palette.border),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Text(
                      'SmartPOS',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _Palette.ink,
                      ),
                    ),
                  ),
                  Center(
                    child: Text(
                      'Invoice',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: _Palette.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const _SaleLine(label: 'Voucher No.', value: 'SP-0001'),
                  _SaleLine(
                    label: _SmartPOSSample.productName,
                    value: '1 × ${_SmartPOSSample.priceLabel}',
                  ),
                  _SaleLine(
                    label: 'Subtotal',
                    value: _SmartPOSSample.priceLabel,
                  ),
                  const _SaleLine(label: 'Discount', value: 'MMK 0'),
                  _SaleLine(
                    label: 'Total',
                    value: _SmartPOSSample.priceLabel,
                    strong: true,
                    large: true,
                  ),
                  const _SaleLine(label: 'Payment', value: 'Cash'),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton.icon(
                      onPressed: null,
                      style: FilledButton.styleFrom(
                        backgroundColor: _Palette.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: Icon(
                        printPressed
                            ? Icons.check_rounded
                            : Icons.print_rounded,
                        size: 17,
                      ),
                      label: Text(
                        printPressed ? 'Printed' : 'Print',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const _PhoneNavBar(),
      ],
    );
  }
}

class _DashboardPreviewScreen extends StatelessWidget {
  const _DashboardPreviewScreen({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _PhoneStatusBar(),
        _MiniTopBar(title: 'Dashboard', trailing: Icons.refresh_rounded),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Total Sales hero (real dashboard: all-time revenue) with
                // Avg. Order Value nested, matching the app's Sales Summary.
                _Reveal(
                  progress: _segment(progress, 0.0, 0.15, Curves.easeOutCubic),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _Palette.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Sales',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.white.withValues(alpha: 0.82),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _SmartPOSSample.priceLabel,
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _HeroMini(
                                label: 'Sales Summary',
                                value: '1 order',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _HeroMini(
                                label: 'Avg. Order Value',
                                value: _SmartPOSSample.priceLabel,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // The app's real KPI tiles.
                Row(
                  children: [
                    Expanded(
                      child: _KpiCard(
                        label: 'Total Products',
                        value: '1',
                        icon: Icons.inventory_2_outlined,
                        color: const Color(0xFF16A34A),
                        progress: _segment(
                          progress,
                          0.0,
                          0.45,
                          Curves.easeOutCubic,
                        ),
                        delay: 0.1,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _KpiCard(
                        label: 'Total Items Sold',
                        value: '1',
                        icon: Icons.shopping_cart_outlined,
                        color: const Color(0xFF3B82F6),
                        progress: _segment(
                          progress,
                          0.0,
                          0.45,
                          Curves.easeOutCubic,
                        ),
                        delay: 0.2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _KpiCard(
                        label: 'Low Stock Items',
                        value: '0',
                        icon: Icons.warning_amber_outlined,
                        color: const Color(0xFFF59E0B),
                        progress: _segment(
                          progress,
                          0.0,
                          0.45,
                          Curves.easeOutCubic,
                        ),
                        delay: 0.3,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _KpiCard(
                        label: 'Orders',
                        value: '1',
                        icon: Icons.receipt_long_outlined,
                        color: _Palette.primary,
                        progress: _segment(
                          progress,
                          0.0,
                          0.45,
                          Curves.easeOutCubic,
                        ),
                        delay: 0.4,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Recent Sales',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _Palette.ink,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 150,
                  child: _SalesTrendCard(
                    progress: _segment(
                      progress,
                      0.15,
                      0.5,
                      Curves.easeOutCubic,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const _StockStatusCard(),
              ],
            ),
          ),
        ),
        _PhoneNavBar(),
      ],
    );
  }
}

class _HeroMini extends StatelessWidget {
  const _HeroMini({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 9,
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.progress,
    required this.delay,
  });
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final double progress;
  final double delay;

  @override
  Widget build(BuildContext context) {
    final p = ((progress - delay) / (1 - delay)).clamp(0.0, 1.0);
    return Transform.translate(
      offset: Offset(0, 20 * (1 - p)),
      child: Opacity(
        opacity: p,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _Palette.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _Palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 16, color: color),
                  ),
                  const Spacer(),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _Palette.ink,
                  ),
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(fontSize: 10, color: _Palette.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SalesTrendCard extends StatelessWidget {
  const _SalesTrendCard({required this.progress});

  static const _heights = [0.32, 0.46, 0.38, 0.62, 0.52, 0.78, 0.95];

  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
      decoration: BoxDecoration(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _Palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Sales',
                style: _poppins(8.5, FontWeight.w700, _Palette.ink),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _Palette.selection,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'This month',
                  style: _poppins(5.5, FontWeight.w600, _Palette.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var index = 0; index < _heights.length; index++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: FractionallySizedBox(
                        heightFactor:
                            _heights[index] * progress.clamp(0.0, 1.0),
                        alignment: Alignment.bottomCenter,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: index == _heights.length - 1
                                  ? [_Palette.primary, const Color(0xFF9A7FF0)]
                                  : [
                                      _Palette.primary.withValues(alpha: 0.34),
                                      _Palette.primary.withValues(alpha: 0.10),
                                    ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StockStatusCard extends StatelessWidget {
  const _StockStatusCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
      decoration: BoxDecoration(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _Palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Stock status',
                style: _poppins(8, FontWeight.w700, _Palette.ink),
              ),
              const Spacer(),
              Text(
                '24 products',
                style: _poppins(6, FontWeight.w500, _Palette.muted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Row(
              children: [
                Expanded(
                  flex: 18,
                  child: Container(height: 6, color: _Palette.successFg),
                ),
                Expanded(
                  flex: 4,
                  child: Container(height: 6, color: _Palette.warningFg),
                ),
                Expanded(
                  flex: 2,
                  child: Container(height: 6, color: _Palette.dangerFg),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          const Row(
            children: [
              Expanded(
                child: _StockLegend(
                  dot: _Palette.successFg,
                  label: 'In stock',
                  value: '18',
                ),
              ),
              Expanded(
                child: _StockLegend(
                  dot: _Palette.warningFg,
                  label: 'Low',
                  value: '4',
                ),
              ),
              Expanded(
                child: _StockLegend(
                  dot: _Palette.dangerFg,
                  label: 'Out',
                  value: '2',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StockLegend extends StatelessWidget {
  const _StockLegend({
    required this.dot,
    required this.label,
    required this.value,
  });

  final Color dot;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(shape: BoxShape.circle, color: dot),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _poppins(6, FontWeight.w500, _Palette.muted),
          ),
        ),
        const SizedBox(width: 3),
        Text(value, style: _poppins(6.5, FontWeight.w700, _Palette.ink)),
      ],
    );
  }
}

TextStyle _poppins(
  double size,
  FontWeight weight,
  Color color, {
  double? letterSpacing,
  double height = 1.25,
}) {
  return GoogleFonts.poppins(
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: letterSpacing,
    height: height,
  );
}
