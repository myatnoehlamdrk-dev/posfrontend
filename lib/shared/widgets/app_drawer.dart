import 'package:flutter/material.dart';
import 'package:posfrontend/shared/theme/app_dimens.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/core/auth/session_cleanup.dart';
import 'package:posfrontend/features/auth/presentation/screens/login_screen.dart';
import 'package:posfrontend/features/product/presentation/screens/products_catalog_screen.dart';
import 'package:posfrontend/features/product/presentation/screens/add_product_options_screen.dart';
import 'package:posfrontend/features/sale/presentation/screens/sale_items_screen.dart';
import 'package:posfrontend/features/sale/presentation/screens/quick_sale_screen.dart';
import 'package:posfrontend/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:posfrontend/features/inventory/presentation/screens/inventory_screen.dart';
import 'package:posfrontend/features/inventory/presentation/screens/inventory_overview_screen.dart';
import 'package:posfrontend/features/purchase/presentation/screens/purchase_items_screen.dart';
import 'package:posfrontend/features/settings/presentation/screens/settings_screen.dart';
import 'package:posfrontend/features/sale_analysis/presentation/screens/sale_analysis_screen.dart';
import 'package:posfrontend/features/cart/presentation/screens/add_to_cart_screen.dart';

import 'package:posfrontend/shared/l10n/app_strings.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/app_page_transitions.dart';
import 'package:posfrontend/shared/widgets/auth_scope.dart';

/// Stable identity for a drawer destination.
///
/// This used to be the display label itself, so `_onTap` did a `switch` over
/// strings like 'Sale Item' and every screen passed `activeItem: 'Dashboard'`.
/// That made the English copy load-bearing: translating the labels would have
/// silently broken navigation and the active-item highlight. Identity now lives
/// here, and [label] is only the English source text used to look up a
/// translation.
///
/// These eight destinations used to carry an `iconColor` each — purple, teal,
/// green, orange, blue, pink, indigo, slate. Four were duplicates of names
/// already in `AppColors` and four existed nowhere else, and because they were
/// `const` inside an enum none of them could vary by brightness, so every one
/// was wrong in dark mode.
///
/// The hues also carried no meaning: there is no system in which "cart" is
/// orange and "inventory" is blue. Colour that encodes nothing still costs
/// attention, and it fights the brand purple on every drawer open. Position and
/// the icon shape already identify the destination; the accent now marks the one
/// thing that genuinely differs, which is where you are.
enum DrawerDestination {
  dashboard(label: 'Dashboard', icon: Icons.dashboard_outlined),

  /// Sell from the shelf: a category-filtered product grid with the cart
  /// beside it, where a tap is a line and the sale is made in place. The
  /// history of those sales is [saleItem]; this is where they are created.
  quickSale(label: 'Sale', icon: Icons.point_of_sale_outlined),
  product(label: 'Product', icon: Icons.category_outlined),
  addProduct(label: 'Add Product', icon: Icons.add_circle_outline),

  /// The old Inventory destination, now named Shop: choose which shop
  /// inventory (private or shared) to work in.
  inventory(label: 'Shop', icon: Icons.storefront_outlined),

  /// Stock overview for the shop, and the entry point to the inventory screens
  /// below it (add/edit store, adjust stock, inventory products).
  ///
  /// Intentionally not listed in the drawer: this inventory management area is
  /// disconnected from drawer navigation. The destination is kept only so
  /// `InventoryOverviewScreen` still has an identity to pass to [AppShell];
  /// nothing navigates to it, so the whole subtree is unreachable from the UI.
  /// The Shop destination above remains in the drawer.
  inventoryOverview(
    label: 'Inventory',
    icon: Icons.inventory_2_outlined,
    showInDrawer: false,
  ),

  /// Reached from the Add Product options screen rather than the drawer, since
  /// it is part of that flow. It stays a destination so its own screen can
  /// still mark the matching entry active and route tracking can pop back to
  /// it; [showInDrawer] keeps it out of the sidebar list.
  addToCart(
    label: 'Add to Cart',
    icon: Icons.shopping_cart_outlined,
    showInDrawer: false,
  ),
  saleItem(label: 'Sale Item', icon: Icons.receipt_long_outlined),
  purchaseItem(label: 'Purchase Item', icon: Icons.local_shipping_outlined),
  saleAnalysis(label: 'Finance', icon: Icons.analytics_outlined),
  setting(label: 'Setting', icon: Icons.settings_outlined);

  const DrawerDestination({
    required this.label,
    required this.icon,
    this.showInDrawer = true,
  });

  /// English source text. Looked up in the translation store; never compared
  /// for equality.
  final String label;

  final IconData icon;

  /// Whether this destination appears in the drawer's navigation list.
  ///
  /// Some destinations are only reachable from another screen — Add to Cart
  /// lives under Add Product — and would otherwise duplicate a parent entry in
  /// the sidebar. They remain valid destinations for route tracking and the
  /// active-item highlight; they are just not listed.
  final bool showInDrawer;

  /// The route name this destination's screen is pushed under, so a live copy
  /// can be found again later. The enum's own name — stable, unique, and not
  /// the (translated) label the old switch used to compare on.
  String get routeName => name;

  String localized(AppStrings strings) => strings.t(label);

  Widget get screen => switch (this) {
    DrawerDestination.dashboard => const DashboardScreen(),
    DrawerDestination.inventory => const InventoryScreen(),
    DrawerDestination.inventoryOverview => const InventoryOverviewScreen(),
    DrawerDestination.product => const ProductsCatalogScreen(),
    DrawerDestination.addProduct => const AddProductOptionsScreen(),
    DrawerDestination.saleItem => const SaleItemScreen(),
    DrawerDestination.quickSale => const QuickSaleScreen(),
    DrawerDestination.purchaseItem => const PurchaseItemsScreen(),
    DrawerDestination.saleAnalysis => const SaleAnalysisScreen(),
    DrawerDestination.addToCart => const AddToCartScreen(),
    DrawerDestination.setting => const SettingsScreen(),
  };
}

class AppDrawer extends StatefulWidget {
  final DrawerDestination active;

  const AppDrawer({super.key, this.active = DrawerDestination.dashboard});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  DrawerDestination get active => widget.active;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Drawer(
      child: Container(
        color: p.surface,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: AppColors.brandRamp,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.brandPurple.withValues(alpha: 0.35),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -30,
                    top: -40,
                    child: Container(
                      width: 130,
                      height: 130,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.10),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 24,
                    bottom: -50,
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      MediaQuery.of(context).padding.top + 20,
                      20,
                      22,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                          ),
                          child: const Icon(
                            Icons.storefront_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: 'smart',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                    TextSpan(
                                      text: 'pos',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w500,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const TextSpan(
                                      text: '.',
                                      style: TextStyle(color: Colors.white),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: AppTypography.titleLargeSize,
                                  letterSpacing: -1,
                                  height: 1,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                // Some translations (the Myanmar "Purchase
                                // Item" label, for example) are wider than the
                                // ~140px left next to the logo. Let the badge
                                // wrap to a second line instead of overflowing
                                // the drawer.
                                child: Text(
                                  active.localized(context.l10n),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: AppTypography.labelSmallSize,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Scrollbar(
                child: SingleChildScrollView(
                  // Extra room at the bottom so the last destination can scroll
                  // fully clear of the divider instead of being clipped against
                  // the Logout row.
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 8, bottom: 6),
                        child: Text(
                          'MENU',
                          style: TextStyle(
                            color: p.textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ),
                      ..._buildNavItems(context),
                    ],
                  ),
                ),
              ),
            ),
            Divider(height: 1, color: p.border),
            const _LogoutTile(),
            const SizedBox(height: AppSpacing.s16),
          ],
        ),
      ),
    );
  }

  /// Builds the visible destinations, each fading and sliding in a little
  /// after the one above it so the drawer opens with a gentle cascade rather
  /// than all at once.
  List<Widget> _buildNavItems(BuildContext context) {
    final visible = DrawerDestination.values
        .where((d) => d.showInDrawer)
        .toList();
    final items = <Widget>[];
    for (var i = 0; i < visible.length; i++) {
      final start = (i * 0.06).clamp(0.0, 0.5);
      final animation = CurvedAnimation(
        parent: _controller,
        curve: Interval(
          start,
          (start + 0.5).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic,
        ),
      );
      items.add(
        FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(-0.12, 0),
              end: Offset.zero,
            ).animate(animation),
            child: _navItem(context, visible[i]),
          ),
        ),
      );
    }
    return items;
  }

  Widget _navItem(BuildContext context, DrawerDestination destination) {
    final p = context.palette;
    final active = destination == this.active;
    // Idle icons are one neutral for all nine destinations; the brand accent is
    // spent on the active row only. See [DrawerDestination] for why the eight
    // per-item hues that preceded [DrawerDestination.quickSale] went.
    final idleIcon = p.textSecondary;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        gradient: active
            ? LinearGradient(
                colors: [
                  p.primary.withValues(alpha: 0.16),
                  p.primary.withValues(alpha: 0.04),
                ],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              )
            : null,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active
              ? p.primary.withValues(alpha: 0.35)
              : Colors.transparent,
        ),
      ),
      child: Material(
        // The tint belongs to the Container, so the tile needs its own
        // (transparent) Material to paint pressed feedback on — otherwise the
        // tint hides the ink and Flutter flags the tile in debug builds.
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _onTap(context, destination),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: active
                        ? const LinearGradient(
                            colors: AppColors.brandRamp,
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : null,
                    color: active ? null : p.chipBg,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: p.primary.withValues(alpha: 0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    destination.icon,
                    color: active ? Colors.white : idleIcon,
                    size: AppIconSize.md,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    destination.localized(context.l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      // `accentText`, not `primary`: this is text on the page,
                      // not a fill, and on a dark surface the fill value only
                      // reaches 2.54:1.
                      color: active ? p.accentText : p.textPrimary,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      fontSize: AppTypography.bodyMediumSize,
                    ),
                  ),
                ),
                AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: active ? 1 : 0,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _onTap(BuildContext context, DrawerDestination destination) {
    // Close the drawer before navigating, but only when there is one. On a wide
    // window the sidebar is permanent — there is no `DrawerController` and
    // `isDrawerOpen` is false — so this must be a no-op there; popping the
    // navigator instead would have taken the user off the page they tapped.
    //
    // `closeDrawer()` rather than `Navigator.pop()`: it is the API that actually
    // owns this, it runs the open/close animation, and it cannot pop a page route
    // if this ever runs while the drawer is not the top route.
    // Close the drawer before navigating, and only when there is one. On a wide
    // window the sidebar is permanent — no `DrawerController`, so `isDrawerOpen`
    // is false — and this must be a no-op there.
    //
    // `closeDrawer()` rather than `Navigator.pop()`: it is the API that owns this,
    // it runs the open/close animation, and it cannot pop a page route even if
    // this ever runs while the drawer is not the top route. The old
    // `Navigator.pop()` was already guarded by `isDrawerOpen`, so it was not the
    // source of the sidebar disappearing — it is just the wrong tool.
    final scaffold = Scaffold.maybeOf(context);
    final drawerOpen = scaffold?.isDrawerOpen ?? false;
    if (drawerOpen) scaffold!.closeDrawer();

    if (destination == active) return;

    navigateToDestination(context, destination);
  }
}

/// Mirrors the root navigator's live route stack, bottom to top, so
/// navigation can ask "is there already a screen for this drawer item, and is
/// anything standing in front of it?" before pushing another one.
///
/// Flutter exposes no public way to read a navigator's history, and guessing
/// with [Navigator.popUntil] is dangerous: with a predicate that never
/// matches it keeps popping until the stack is empty. So the answer is
/// tracked from the observer callbacks instead — every push, pop, remove and
/// replace goes through them, which makes this mirror exact rather than a
/// heuristic. Routes are held by identity, so an unnamed drill-down and a
/// destination that happens to share a screen class cannot be confused.
class DestinationRouteTracker extends NavigatorObserver {
  DestinationRouteTracker();

  /// App-wide instance. Registered once on the root [MaterialApp] navigator —
  /// the only navigator drawer navigation ever addresses.
  static final DestinationRouteTracker instance = DestinationRouteTracker();

  /// The list to hand to `MaterialApp.navigatorObservers`.
  ///
  /// Stable identity on purpose: a fresh list on every rebuild makes the
  /// navigator tear down and re-attach its observers each time the theme or
  /// locale changes, for no reason at all.
  static final List<NavigatorObserver> observers = <NavigatorObserver>[
    instance,
  ];

  /// Live routes, bottom of the stack first.
  final List<Route<dynamic>> routes = <Route<dynamic>>[];

  /// Index of the *topmost* live route named [name], or -1.
  ///
  /// Topmost on purpose: popping stops at the first match coming down from
  /// the top, so this is the copy that will actually be reached — checking
  /// the deepest one instead would report "blocked" by the very duplicate a
  /// previous blocked attempt pushed.
  int lastIndexOf(String name) =>
      routes.lastIndexWhere((route) => route.settings.name == name);

  bool _hasNonDestinationAbove(int index) => routes
      .skip(index + 1)
      .any((route) => !isDestinationRouteName(route.settings.name));

  /// Whether [name] is one of the drawer's own destinations. Anything else is
  /// a drill-down — a product detail, a sale being written — and is never
  /// popped to reach a destination.
  static bool isDestinationRouteName(String? name) =>
      name != null && DrawerDestination.values.any((d) => d.routeName == name);

  void _remove(Route<dynamic> route) => routes.remove(route);

  @override
  void didPush(Route route, Route? previousRoute) => routes.add(route);

  @override
  void didPop(Route route, Route? previousRoute) => _remove(route);

  @override
  void didRemove(Route route, Route? previousRoute) => _remove(route);

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    final old = oldRoute;
    final index = old == null ? -1 : routes.indexOf(old);
    if (index < 0) {
      if (newRoute != null) routes.add(newRoute);
      return;
    }
    final fresh = newRoute;
    if (fresh == null) {
      routes.removeAt(index);
    } else {
      routes[index] = fresh;
    }
  }
}

/// Goes to [destination] without rebuilding what is already on screen.
///
/// This is the fix for the drawer's reload-on-every-tap: the old code pushed
/// a fresh route each time, so returning to Quick Sale ran `initState` →
/// `load()` → skeleton again — even though a live copy of the very same screen
/// was sitting a few routes below, fully loaded, cart and scroll position
/// intact. Now a destination already in the stack is *popped back to* (its
/// State was never disposed, so the frame is instant and nothing is
/// fetched), and only a first-ever visit builds anything.
///
/// Two rules keep that from costing anything else:
///
///  * **drill-downs are never popped.** Routes above the target that are not
///    drawer destinations — a product detail, above all a sale still being
///    written — are somebody's in-progress work, so the pop stops there and a
///    fresh instance is pushed instead. Reopening a screen beats losing what
///    was on it.
///  * **nothing is popped when the destination is absent.** The old
///    `pushReplacement` for non-tab destinations destroyed the screen below —
///    which is exactly why Quick Sale reloaded after a trip to Inventory.
///
/// [force] skips the drill-down guard: it is what "back to the dashboard"
/// means, *leave whatever is on screen*.
///
/// [replace] is for the two hand-offs that must not keep the screen they came
/// from in history — splash and login.
void navigateToDestination(
  BuildContext context,
  DrawerDestination destination, {
  bool replace = false,
  bool force = false,
}) {
  final navigator = Navigator.of(context);
  final name = destination.routeName;
  final tracker = DestinationRouteTracker.instance;

  final index = tracker.lastIndexOf(name);
  final reachable =
      index >= 0 && (force || !tracker._hasNonDestinationAbove(index));
  if (reachable) {
    // Known to be present and unobstructed, so the predicate matches before
    // it can reach the root and the pop cannot empty the stack.
    navigator.popUntil((route) => route.settings.name == name || route.isFirst);
    return;
  }

  final route = PageRouteBuilder<void>(
    settings: RouteSettings(name: name),
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, _, _) => destination.screen,
    transitionsBuilder: (_, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final incoming = Tween<Offset>(
        begin: const Offset(0.04, 0.02),
        end: Offset.zero,
      ).animate(curved);
      final outgoing =
          Tween<Offset>(
            begin: Offset.zero,
            end: const Offset(-0.02, 0),
          ).animate(
            CurvedAnimation(
              parent: secondaryAnimation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            ),
          );
      return SlideTransition(
        position: outgoing,
        child: FadeTransition(
          opacity: curved,
          child: SlideTransition(position: incoming, child: child),
        ),
      );
    },
  );
  if (replace) {
    navigator.pushReplacement(route);
  } else {
    navigator.push(route);
  }
}

class _LogoutTile extends StatefulWidget {
  const _LogoutTile();

  @override
  State<_LogoutTile> createState() => _LogoutTileState();
}

class _LogoutTileState extends State<_LogoutTile> {
  bool _isLoading = false;

  static const Color red = AppColors.red;

  Future<void> _handleLogout() async {
    setState(() => _isLoading = true);
    await endSession();
    if (mounted) {
      AuthScope.updateUserOf(context, null);
      Navigator.of(context).pushAndRemoveUntil(
        AppPageTransitions.fade<void>(const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s4,
      ),
      child: Material(
        // As in [_navItem]: the tile needs a Material of its own to paint its
        // ink on, above the drawer's filled background.
        type: MaterialType.transparency,
        child: ListTile(
          leading: _isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    color: red,
                    strokeWidth: 2.5,
                  ),
                )
              : const Icon(Icons.logout, color: red, size: 22),
          title: Text(
            context.l10n.t('Logout'),
            style: TextStyle(
              color: red,
              fontWeight: FontWeight.w600,
              fontSize: AppTypography.bodyMediumSize,
            ),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          onTap: _isLoading
              ? null
              : () {
                  showDialog(
                    context: context,
                    builder: (ctx) {
                      return AlertDialog(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                        ),
                        title: Text(
                          context.l10n.t('Logout'),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                        content: Text(
                          'Are you sure you want to logout?',
                          style: TextStyle(color: p.textSecondary),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: Text(
                              'Cancel',
                              style: TextStyle(color: p.textSecondary),
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await _handleLogout();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: red,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                              ),
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(context.l10n.t('Logout')),
                          ),
                        ],
                      );
                    },
                  );
                },
        ),
      ),
    );
  }
}
