import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'circa_api.dart';
import 'circa_auth.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _authController.restore();
  runApp(const CircaApp());
}

class CircaApp extends StatelessWidget {
  const CircaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = const ColorScheme.dark(
      primary: AppPalette.primary,
      secondary: AppPalette.aqua,
      surface: AppPalette.surface,
      background: AppPalette.background,
      error: AppPalette.red,
      onPrimary: Colors.black,
      onSecondary: Colors.black,
      onSurface: Colors.white,
      onBackground: Colors.white,
      onError: Colors.black,
    );

    final baseTheme = ThemeData.dark();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Circa',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: AppPalette.background,
        textTheme: GoogleFonts.interTextTheme(
          baseTheme.textTheme,
        ).apply(bodyColor: Colors.white, displayColor: Colors.white),
        iconTheme: const IconThemeData(color: Colors.white),
        sliderTheme: SliderThemeData(
          activeTrackColor: AppPalette.primary,
          inactiveTrackColor: Colors.white.withOpacity(0.12),
          thumbColor: AppPalette.primary,
          overlayColor: AppPalette.primary.withOpacity(0.12),
          trackHeight: 4,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            foregroundColor: Colors.black,
            backgroundColor: AppPalette.primary,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ),
      home: const AuthGate(child: CircaHome()),
    );
  }
}

class AuthGate extends StatelessWidget {
  final Widget child;

  const AuthGate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _authController,
      builder: (context, _) {
        if (!_authController.isConfigured) return child;
        if (_authController.isLoading) {
          return const Scaffold(
            backgroundColor: AppPalette.background,
            body: Center(
              child: CircularProgressIndicator(color: AppPalette.primary),
            ),
          );
        }
        if (!_authController.isSignedIn) {
          return const AuthScreen();
        }
        return child;
      },
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isCreatingAccount = false;
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      if (_isCreatingAccount) {
        await _authController.createAccount(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      } else {
        await _authController.signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
      _postRefreshTick.value++;
    } catch (error) {
      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: AppPalette.background,
      body: Stack(
        children: [
          const AmbientBackground(),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: GlassPanel(
                  padding: const EdgeInsets.all(18),
                  borderRadius: BorderRadius.circular(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Sign in to Circa',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 18),
                      GlassTextField(
                        hint: 'Email',
                        controller: _emailController,
                      ),
                      const SizedBox(height: 12),
                      GlassTextField(
                        hint: 'Password',
                        controller: _passwordController,
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppPalette.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      GradientButton(
                        label: _isSubmitting
                            ? 'Please wait...'
                            : _isCreatingAccount
                            ? 'Create Account'
                            : 'Sign In',
                        onTap: _submit,
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: _isSubmitting
                            ? null
                            : () {
                                setState(() {
                                  _isCreatingAccount = !_isCreatingAccount;
                                  _error = null;
                                });
                              },
                        child: Text(
                          _isCreatingAccount
                              ? 'Already have an account? Sign in'
                              : 'Create a new account',
                        ),
                      ),
                    ],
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

class CircaHome extends StatefulWidget {
  const CircaHome({super.key});

  @override
  State<CircaHome> createState() => _CircaHomeState();
}

class _CircaHomeState extends State<CircaHome> {
  late final PageController _pageController;
  int _currentIndex = 0;
  String _selectedPostType = _templates.first.title;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _handleNavTap(int index) async {
    if (index == 2) {
      final selected = await showPostTypeSheet(
        context,
        selectedTitle: _selectedPostType,
        highlightSelection: false,
      );
      if (selected == null) return;
      setState(() {
        _currentIndex = index;
        _selectedPostType = selected.title;
      });
      _activePostDetail.value = null;
      _pageController.jumpToPage(index);
      return;
    }
    setState(() {
      _currentIndex = index;
    });
    _activePostDetail.value = null;
    _pageController.jumpToPage(index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: false,
      body: Stack(
        children: [
          const AmbientBackground(),
          if (_currentIndex != 0) const BottomScrim(),
          SafeArea(
            bottom: false,
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (index) {
                setState(() {
                  _currentIndex = index;
                });
              },
              children: [
                const ExploreScreen(),
                const MapScreen(),
                PostScreen(
                  isActive: _currentIndex == 2,
                  onCancel: () => _handleNavTap(0),
                  initialPostType: _selectedPostType,
                  onPostTypeChanged: (value) {
                    setState(() {
                      _selectedPostType = value;
                    });
                  },
                ),
                const LikesScreen(),
                const ProfileScreen(),
              ],
            ),
          ),
          ValueListenableBuilder<PostDetailData?>(
            valueListenable: _activePostDetail,
            builder: (context, post, child) {
              return AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  final fade = FadeTransition(opacity: animation, child: child);
                  final slide = SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.08),
                      end: Offset.zero,
                    ).animate(animation),
                    child: fade,
                  );
                  return ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.98,
                      end: 1,
                    ).animate(animation),
                    child: slide,
                  );
                },
                child: post == null
                    ? const SizedBox.shrink()
                    : PostDetailScreen(
                        key: ValueKey('${post.title}-${post.time}'),
                        post: post,
                        onClose: () => _activePostDetail.value = null,
                      ),
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: GlassNavBar(
        currentIndex: _currentIndex,
        onTap: _handleNavTap,
      ),
    );
  }
}

const double kScreenHorizontalPadding = 14;
const double kTitleBarTopInset = 12;
const double kTitleBarHeight = 48;
const LinearGradient kDrawerGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xF22F2F2F), Color(0xF00B0B0B)],
);

EdgeInsets screenBodyPadding(
  BuildContext context, {
  double top = 12,
  double bottom = 16,
  bool includeNavPadding = false,
}) {
  final navHeight = includeNavPadding ? GlassNavBar.totalHeight(context) : 0;
  return EdgeInsets.fromLTRB(
    kScreenHorizontalPadding,
    top,
    kScreenHorizontalPadding,
    navHeight + bottom,
  );
}

double _scaledTextHeight(BuildContext context, double fontSize) {
  final scale = MediaQuery.textScaleFactorOf(context);
  return fontSize * scale * 1.2;
}

double _segmentedHeaderRowHeight(BuildContext context, {double fontSize = 14}) {
  final textHeight = _scaledTextHeight(context, fontSize);
  final segmentedHeight = 12 + 20 + textHeight + 4;
  return math.max(46, segmentedHeight);
}

class AppPalette {
  static const Color background = Color(0xFF050505);
  static const Color surface = Color(0xFF0E0E0E);
  static const Color panel = Color(0xFF141414);
  static const Color panelStrong = Color(0xFF1B1B1B);
  static const Color muted = Color(0xFF9A9A9A);
  static const Color aqua = Color(0xFFF5F5F5);
  static const Color violet = Color(0xFFD0D0D0);
  static const Color peach = Color(0xFFC7C7C7);
  static const Color mint = Color(0xFFFFFFFF);
  static const Color primary = Color(0xFFFFFFFF);
  static const Color gold = Color(0xFFE4B363);
  static const Color rose = Color(0xFFFF7A8A);
  static const Color blue = Color(0xFF6BB7FF);
  static const Color green = Color(0xFF72D58C);
  static const Color orange = Color(0xFFFFA24D);
  static const Color purple = Color(0xFFB089FF);
  static const Color red = Color(0xFFFF6B6B);
}

IconData postTypeIcon(String type) {
  switch (type.toLowerCase()) {
    case 'event':
      return Symbols.event_rounded;
    case 'sale':
      return Symbols.sell_rounded;
    case 'gig':
      return Symbols.handyman_rounded;
    case 'request':
      return Symbols.front_hand_rounded;
    case 'alert':
      return Symbols.warning_amber_rounded;
    case 'likes':
      return Symbols.favorite_rounded;
    case 'nsfw':
      return Symbols.explicit_rounded;
    case 'announcement':
      return Symbols.volunteer_activism_rounded;
    case 'business':
      return Symbols.storefront_rounded;
    case 'general':
      return Symbols.post_rounded;
    default:
      return Symbols.favorite_rounded;
  }
}

Color postTypeColor(String type) {
  switch (type.toLowerCase()) {
    case 'event':
      return AppPalette.blue;
    case 'sale':
      return AppPalette.green;
    case 'gig':
      return AppPalette.orange;
    case 'request':
      return AppPalette.purple;
    case 'alert':
      return AppPalette.red;
    case 'likes':
      return AppPalette.rose;
    case 'nsfw':
      return AppPalette.gold;
    case 'business':
      return AppPalette.aqua;
    case 'general':
      return AppPalette.mint;
    default:
      return AppPalette.mint;
  }
}

Color postTypeMarkerBubbleColor(String type) {
  final accent = postTypeColor(type);
  return Color.alphaBlend(
    accent.withValues(alpha: 0.28),
    const Color(0xFF171A1E),
  );
}

Color postTypeMarkerBorderColor(String type) {
  final accent = postTypeColor(type);
  return accent.withValues(alpha: 0.70);
}

LinearGradient postTypeTileGradient(String type) {
  final accent = postTypeColor(type);
  final isGeneral = type.toLowerCase() == 'general';
  final colors = isGeneral
      ? const [Color(0xFF3A3A3A), Color(0xFF2B2B2B)]
      : [
          Color.alphaBlend(accent.withOpacity(0.26), const Color(0xFF1B1B1B)),
          Color.alphaBlend(accent.withOpacity(0.16), const Color(0xFF1F1F1F)),
        ];
  return LinearGradient(
    colors: colors,
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

String formatPostTypeLabel(String type) {
  switch (type.toLowerCase()) {
    case 'event':
      return 'Events';
    case 'sale':
      return 'Sales';
    case 'gig':
      return 'Gigs';
    case 'request':
      return 'Requests';
    case 'alert':
      return 'Alerts';
    default:
      return type;
  }
}

class MockImages {
  static const String profile =
      'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?auto=format&fit=crop&w=600&q=80';
  static const String openMic =
      'https://images.unsplash.com/photo-1511379938547-c1f69419868d?auto=format&fit=crop&w=1200&q=80';
  static const String barista =
      'https://images.unsplash.com/photo-1509042239860-f550ce710b93?auto=format&fit=crop&w=1200&q=80';
  static const String cat =
      'https://images.unsplash.com/photo-1518791841217-8f162f1e1131?auto=format&fit=crop&w=1200&q=80';
  static const String boxes =
      'https://images.unsplash.com/photo-1505691938895-1758d7feb511?auto=format&fit=crop&w=1200&q=80';
  static const String bike =
      'https://images.unsplash.com/photo-1485965120184-e220f721d03e?auto=format&fit=crop&w=1200&q=80';
  static const String cleanup =
      'https://images.unsplash.com/photo-1469571486292-0ba58a3f068b?auto=format&fit=crop&w=1200&q=80';
  static const String potluck =
      'https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=1200&q=80';
  static const String dog =
      'https://images.unsplash.com/photo-1518717758536-85ae29035b6d?auto=format&fit=crop&w=1200&q=80';
  static const String market =
      'https://images.unsplash.com/photo-1506806732259-39c2d0268443?auto=format&fit=crop&w=1200&q=80';
  static const String yoga =
      'https://images.unsplash.com/photo-1545205597-3d9d02c29597?auto=format&fit=crop&w=1200&q=80';
  static const String art =
      'https://images.unsplash.com/photo-1500530855697-b586d89ba3ee?auto=format&fit=crop&w=1200&q=80';
  static const String coffeeShop =
      'https://images.unsplash.com/photo-1445116572660-236099ec97a0?auto=format&fit=crop&w=1200&q=80';
  static const String studio =
      'https://images.unsplash.com/photo-1520607162513-77705c0f0d4a?auto=format&fit=crop&w=1200&q=80';
  static const String guitar =
      'https://images.unsplash.com/photo-1510915361894-db8b60106cb1?auto=format&fit=crop&w=1200&q=80';
}

final CircaAuthController _authController = CircaAuthController();
final CircaApi _circaApi = CircaApi(
  authTokenProvider: () => _authController.idToken,
);
final ValueNotifier<int> _postRefreshTick = ValueNotifier(0);

ExploreCardData _exploreCardFromPost(CircaPost post) {
  final gradient = postTypeTileGradient(post.type);
  return ExploreCardData(
    id: post.id,
    title: post.title,
    type: post.type,
    distance: 'Nearby',
    description: post.description,
    icon: postTypeIcon(post.type),
    gradient: gradient.colors,
    imageUrl: post.images.isNotEmpty ? post.images.first : '',
    location: post.location,
  );
}

SearchResultData _searchResultFromPost(CircaPost post, int index) {
  final gradient = postTypeTileGradient(post.type);
  return SearchResultData(
    id: post.id,
    title: post.title,
    tag: post.type,
    height: _likeMasonryHeights[index % _likeMasonryHeights.length],
    gradient: gradient.colors,
    imageUrl: post.images.isNotEmpty ? post.images.first : '',
  );
}

MapPostData _mapPostFromPost(CircaPost post) {
  return MapPostData(
    id: post.id,
    title: post.title,
    type: post.type,
    address: post.address,
    location: post.location,
    description: post.description,
    lat: post.lat ?? 37.7887,
    lng: post.lng ?? -122.4041,
    time: post.displayTime,
    host: post.host,
    images: post.images,
    authorName: post.profile?.displayName,
    authorHandle: post.profile?.handle,
    price: post.price,
    rateAmount: post.rateAmount,
    rateDetail: post.rateDetail,
    phone: post.phone,
    email: post.email,
    chat: post.chat,
  );
}

LikeData _likeFromPost(CircaPost post, String status) {
  return LikeData(
    id: post.id,
    title: post.title,
    type: post.type,
    status: status,
    imageUrl: post.images.isNotEmpty ? post.images.first : '',
    location: post.location,
  );
}

PostDetailData _detailFromPost(CircaPost post, {bool isOwner = false}) {
  return PostDetailData(
    title: post.title,
    type: post.type,
    address: post.address,
    location: post.location,
    description: post.description,
    price: post.price,
    rateAmount: post.rateAmount,
    rateDetail: post.rateDetail,
    phone: post.phone,
    email: post.email,
    chat: post.chat,
    time: post.displayTime,
    host: post.host,
    images: post.images,
    authorName: post.profile?.displayName,
    authorHandle: post.profile?.handle,
    isOwner: isOwner,
  );
}

class AmbientBackground extends StatelessWidget {
  const AmbientBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: AppPalette.background),
    );
  }
}

class ScreenTitleBar extends StatelessWidget {
  final String title;
  final List<Widget> actions;

  const ScreenTitleBar({
    super.key,
    required this.title,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleStyle = theme.textTheme.headlineMedium?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
    );
    return SizedBox(
      height: kTitleBarHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: kScreenHorizontalPadding,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(title, style: titleStyle),
            const Spacer(),
            for (int i = 0; i < actions.length; i++) ...[
              actions[i],
              if (i != actions.length - 1) const SizedBox(width: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class ScreenScaffold extends StatelessWidget {
  final String title;
  final List<Widget> actions;
  final Widget body;
  final EdgeInsetsGeometry? bodyPadding;
  final bool scrollable;
  final ScrollPhysics? physics;

  const ScreenScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.bodyPadding,
    this.scrollable = false,
    this.physics,
  });

  @override
  Widget build(BuildContext context) {
    final content = scrollable
        ? SingleChildScrollView(
            padding: bodyPadding,
            physics: physics ?? const BouncingScrollPhysics(),
            child: body,
          )
        : bodyPadding != null
        ? Padding(padding: bodyPadding!, child: body)
        : body;
    return Column(
      children: [
        const SizedBox(height: kTitleBarTopInset),
        ScreenTitleBar(title: title, actions: actions),
        Expanded(child: content),
      ],
    );
  }
}

class GlowOrb extends StatelessWidget {
  final Color color;
  final double size;

  const GlowOrb({super.key, required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withOpacity(0)]),
      ),
    );
  }
}

class BottomScrim extends StatelessWidget {
  const BottomScrim({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 160,
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black.withOpacity(0.45),
                Colors.black.withOpacity(0.75),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final Color? color;
  final double blur;
  final bool showShadow;

  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.color,
    this.blur = 18,
    this.showShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: color ?? Colors.white.withOpacity(0.06),
            borderRadius: borderRadius,
            border: Border.all(color: Colors.white.withOpacity(0.12)),
            boxShadow: showShadow
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 24,
                      offset: const Offset(0, 14),
                    ),
                  ]
                : null,
          ),
          child: child,
        ),
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color? color;
  final double? fill;
  final bool showShadow;

  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.color,
    this.fill,
    this.showShadow = true,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: GlassPanel(
        padding: const EdgeInsets.all(12),
        borderRadius: BorderRadius.circular(16),
        showShadow: showShadow,
        child: Icon(icon, size: 22, color: color, fill: fill ?? 1),
      ),
    );
  }
}

class OutlineIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? label;

  const OutlineIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: label != null ? 12 : 0,
          vertical: 10,
        ),
        width: label != null ? null : 42,
        height: 42,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.25)),
          color: Colors.white.withOpacity(0.04),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18),
              if (label != null) ...[
                const SizedBox(width: 8),
                Text(
                  label!,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class SimpleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const SimpleIconButton({super.key, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(width: 36, height: 36, child: Icon(icon, size: 20)),
    );
  }
}

class GlassNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  static const double baseHeight = 64;
  static double totalHeight(BuildContext context) =>
      baseHeight + MediaQuery.of(context).padding.bottom;

  const GlassNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      _NavItem(icon: Symbols.post_rounded, label: 'Explore'),
      _NavItem(icon: Symbols.map_rounded, label: 'Map'),
      _NavItem(icon: Icons.add, label: 'Post', isCenter: true),
      _NavItem(icon: Symbols.favorite_rounded, label: 'Likes'),
      _NavItem(icon: Symbols.person_rounded, label: 'Profile'),
    ];

    final bottomInset = MediaQuery.of(context).padding.bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          height: baseHeight + bottomInset,
          padding: EdgeInsets.fromLTRB(12, 12, 12, bottomInset),
          decoration: BoxDecoration(
            color: AppPalette.panelStrong,
            border: Border(
              top: BorderSide(color: Colors.white.withOpacity(0.08)),
            ),
          ),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Row(
              children: List.generate(items.length, (index) {
                final item = items[index];
                final isSelected = index == currentIndex;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => onTap(index),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: item.isCenter
                                ? AppPalette.primary
                                : isSelected
                                ? Colors.white.withOpacity(0.18)
                                : Colors.white.withOpacity(0.06),
                            boxShadow: item.isCenter ? null : null,
                            border: Border.all(
                              color: Colors.white.withOpacity(
                                item.isCenter ? 0.0 : 0.1,
                              ),
                            ),
                          ),
                          child: Icon(
                            item.icon,
                            color: item.isCenter
                                ? AppPalette.background
                                : isSelected
                                ? Colors.white
                                : Colors.white.withOpacity(0.65),
                            fill: item.isCenter ? null : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  final bool isCenter;

  _NavItem({required this.icon, required this.label, this.isCenter = false});
}

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  double _radius = 5.0;
  bool _showNsfw = false;
  bool _onlyActive = true;
  bool _includeLiked = false;
  String _sortMode = 'Nearby';
  Map<String, bool> _postTypes = {
    'General': true,
    'Event': true,
    'Sale': true,
    'Gig': true,
    'Request': true,
    'Alert': true,
  };
  final List<ExploreCardData> _likedCards = [];
  final List<ExploreCardData> _dismissedCards = [];
  late List<ExploreCardData> _stackCards;
  Timer? _loadingTimer;
  bool _isUpdating = false;
  String? _apiError;

  @override
  void initState() {
    super.initState();
    _stackCards = List.of(_exploreCards);
    _postRefreshTick.addListener(_loadPosts);
    unawaited(_loadPosts());
  }

  @override
  void dispose() {
    _loadingTimer?.cancel();
    _postRefreshTick.removeListener(_loadPosts);
    super.dispose();
  }

  Future<void> _loadPosts() async {
    if (!mounted) return;
    setState(() {
      _isUpdating = true;
      _apiError = null;
    });
    try {
      final posts = await _circaApi.fetchPosts(radiusMiles: _radius);
      if (!mounted) return;
      setState(() {
        _stackCards = posts.take(18).map(_exploreCardFromPost).toList();
        _isUpdating = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stackCards = List.of(_exploreCards);
        _isUpdating = false;
        _apiError = 'Using local sample posts';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ScreenScaffold(
      title: 'Explore',
      actions: [
        GlassIconButton(
          icon: Symbols.search_rounded,
          onTap: () => _openSearch(context),
        ),
        GlassIconButton(
          icon: Symbols.settings_rounded,
          onTap: () => _openExploreSettings(context),
        ),
      ],
      bodyPadding: screenBodyPadding(context, top: 12, bottom: 0),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final deckHeight = constraints.maxHeight;
          return Stack(
            alignment: Alignment.center,
            children: [
              ExploreSwipeDeck(
                height: deckHeight,
                cards: _stackCards,
                onIncreaseRadius: () => _openExploreSettings(context),
                onOpen: _openExplorePost,
                onSwipe: (card, direction) {
                  setState(() {
                    _stackCards.remove(card);
                  });
                  if (direction == SwipeDirection.right) {
                    _likePost(card);
                  } else {
                    _dismissPost(card);
                  }
                },
              ),
              if (_isUpdating)
                Positioned(
                  top: 12,
                  right: 16,
                  child: GlassPanel(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(
                              AppPalette.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Updating posts',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppPalette.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_apiError != null && !_isUpdating)
                Positioned(
                  top: 12,
                  left: 16,
                  child: GlassPanel(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    child: Text(
                      _apiError!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppPalette.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  void _triggerRadiusUpdate() {
    _loadingTimer?.cancel();
    setState(() {
      _isUpdating = true;
    });
    _loadingTimer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      unawaited(_loadPosts());
    });
  }

  void _openExplorePost(ExploreCardData card) {
    unawaited(_openExplorePostFromApi(card));
  }

  Future<void> _openExplorePostFromApi(ExploreCardData card) async {
    if (card.id.isNotEmpty) {
      try {
        final post = await _circaApi.fetchPost(card.id);
        if (!mounted) return;
        _openPostDetail(context, _detailFromPost(post));
        return;
      } catch (_) {}
    }
    final isGig = card.type.toLowerCase() == 'gig';
    final detail = PostDetailData(
      title: card.title,
      type: card.type,
      address: 'Location shared in post',
      location: card.location,
      description:
          'Details coming from the original post. Tap Open Post to see the full announcement.',
      rateAmount: isGig ? '\$24' : null,
      rateDetail: isGig ? 'per hour' : null,
      time: 'Active now',
      host: 'Circa Community',
      images: [card.imageUrl],
      authorName: 'Avery Lin',
      authorHandle: '@averylin',
    );
    _openPostDetail(context, detail);
  }

  void _likePost(ExploreCardData card) {
    _likedCards.add(card);
    if (card.id.isNotEmpty) {
      unawaited(_circaApi.likePost(card.id));
    }
  }

  void _dismissPost(ExploreCardData card) {
    _dismissedCards.add(card);
  }

  void _openSearch(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const SearchSheet(),
    );
  }

  void _openExploreSettings(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ExploreSettingsSheet(
        radius: _radius,
        showNsfw: _showNsfw,
        onlyActive: _onlyActive,
        includeLiked: _includeLiked,
        sortMode: _sortMode,
        postTypes: _postTypes,
        onApply:
            (radius, showNsfw, onlyActive, includeLiked, sortMode, postTypes) {
              setState(() {
                _radius = radius;
                _showNsfw = showNsfw;
                _onlyActive = onlyActive;
                _includeLiked = includeLiked;
                _sortMode = sortMode;
                _postTypes = Map<String, bool>.from(postTypes);
              });
              _triggerRadiusUpdate();
            },
      ),
    );
  }
}

class ExploreCardData {
  final String id;
  final String title;
  final String type;
  final String distance;
  final String description;
  final IconData icon;
  final List<Color> gradient;
  final String imageUrl;
  final String? location;

  const ExploreCardData({
    this.id = '',
    required this.title,
    required this.type,
    required this.distance,
    required this.description,
    required this.icon,
    required this.gradient,
    required this.imageUrl,
    this.location,
  });
}

const _exploreCards = [
  ExploreCardData(
    title: 'Open Mic Night',
    type: 'Event',
    distance: '0.7 mi',
    description: 'Live sets, open signup, and local performers all night.',
    icon: Icons.mic,
    gradient: [Color(0xFF2B2B2B), Color(0xFF0F0F0F)],
    imageUrl: MockImages.openMic,
    location: 'Barley & Grain',
  ),
  ExploreCardData(
    title: 'Morning Barista',
    type: 'Gig',
    distance: '1.2 mi',
    description: 'Cafe hiring for early shift, weekends optional.',
    icon: Icons.local_cafe,
    gradient: [Color(0xFF2E2416), Color(0xFF101010)],
    imageUrl: MockImages.barista,
    location: 'Hearthside Cafe',
  ),
  ExploreCardData(
    title: 'Lost Cat Near 4th Ave',
    type: 'Alert',
    distance: '0.4 mi',
    description: 'Grey tabby, green eyes, last seen by the park.',
    icon: Icons.pets,
    gradient: [Color(0xFF1F1F1F), Color(0xFF0E0E0E)],
    imageUrl: MockImages.cat,
    location: 'Gold Medal Park',
  ),
  ExploreCardData(
    title: 'Need Moving Boxes',
    type: 'Request',
    distance: '2.3 mi',
    description: 'Looking for medium boxes, can pick up today.',
    icon: Icons.inventory_2,
    gradient: [Color(0xFF2A2A2A), Color(0xFF111111)],
    imageUrl: MockImages.boxes,
    location: 'North Loop',
  ),
  ExploreCardData(
    title: 'Vintage Bike Sale',
    type: 'Sale',
    distance: '1.5 mi',
    description: 'Restored commuter bikes, test rides available.',
    icon: Icons.directions_bike,
    gradient: [Color(0xFF2E2E2E), Color(0xFF0F0F0F)],
    imageUrl: MockImages.bike,
    location: 'North Loop Vintage Garage',
  ),
  ExploreCardData(
    title: 'Community Cleanup',
    type: 'Event',
    distance: '0.9 mi',
    description: 'Join neighbors for a park cleanup Saturday.',
    icon: Icons.volunteer_activism,
    gradient: [Color(0xFF262626), Color(0xFF0C0C0C)],
    imageUrl: MockImages.cleanup,
    location: 'West River Park',
  ),
];

class ExploreCard extends StatelessWidget {
  final ExploreCardData item;
  final VoidCallback onInfoTap;

  const ExploreCard({super.key, required this.item, required this.onInfoTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = postTypeColor(item.type);
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.network(
              item.imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: item.gradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withOpacity(0.0),
                    Colors.black.withOpacity(0.9),
                  ],
                  stops: const [0.6, 1.0],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.white.withOpacity(0.12),
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: GestureDetector(
              onTap: onInfoTap,
              child: GlassPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                borderRadius: BorderRadius.circular(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            accent.withOpacity(0.35),
                            accent.withOpacity(0.12),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: accent),
                      ),
                      child: Icon(
                        postTypeIcon(item.type),
                        size: 20,
                        color: accent,
                        fill: 1,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppPalette.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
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

enum SwipeDirection { left, right }

class ExploreSwipeDeck extends StatelessWidget {
  final double height;
  final List<ExploreCardData> cards;
  final void Function(ExploreCardData card, SwipeDirection direction) onSwipe;
  final VoidCallback onIncreaseRadius;
  final ValueChanged<ExploreCardData> onOpen;

  const ExploreSwipeDeck({
    super.key,
    required this.height,
    required this.cards,
    required this.onSwipe,
    required this.onIncreaseRadius,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (cards.isEmpty) {
      return Center(
        child: GlassPanel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          borderRadius: BorderRadius.circular(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.done_all, color: AppPalette.mint, size: 34),
              const SizedBox(height: 8),
              Text(
                'You’re all caught up',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'No more new posts in your area. Try increasing your radius to view more.',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: AppPalette.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final visibleCount = math.min(3, cards.length);
          const double layoutStep = 22.0;
          final deckWidth = constraints.maxWidth;
          final cardHeight = math.max(
            0.0,
            height - layoutStep * (visibleCount - 1),
          );
          final cardSize = Size(deckWidth, cardHeight);

          return SizedBox(
            width: deckWidth,
            height: height,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                for (int i = visibleCount - 1; i >= 0; i--)
                  _buildStackCard(
                    context,
                    cards[i],
                    index: i,
                    cardSize: cardSize,
                    isTop: i == 0,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStackCard(
    BuildContext context,
    ExploreCardData card, {
    required int index,
    required Size cardSize,
    required bool isTop,
  }) {
    final scale = 1 - index * 0.035;
    const double peekStep = 12.0;
    final yOffset = peekStep * index;
    final cardWidget = SizedBox(
      width: cardSize.width,
      height: cardSize.height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.18),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ExploreCard(item: card, onInfoTap: () => onOpen(card)),
      ),
    );

    return AnimatedPositioned(
      key: ValueKey('stack-${card.title}'),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      top: yOffset,
      left: 0,
      right: 0,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        scale: scale,
        alignment: Alignment.bottomCenter,
        child: isTop
            ? SwipeCard(
                child: cardWidget,
                onSwiped: (direction) => onSwipe(card, direction),
              )
            : IgnorePointer(child: cardWidget),
      ),
    );
  }
}

class SwipeCard extends StatefulWidget {
  final Widget child;
  final ValueChanged<SwipeDirection> onSwiped;

  const SwipeCard({super.key, required this.child, required this.onSwiped});

  @override
  State<SwipeCard> createState() => _SwipeCardState();
}

class _SwipeCardState extends State<SwipeCard>
    with SingleTickerProviderStateMixin {
  Offset _offset = Offset.zero;
  late final AnimationController _controller;
  Animation<Offset>? _animation;
  bool _isAnimating = false;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 260),
        )..addListener(() {
          if (_animation != null) {
            setState(() {
              _offset = _animation!.value;
            });
          }
        });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(Offset target, {VoidCallback? onComplete}) {
    _controller.stop();
    _controller.reset();
    _isAnimating = true;
    _animation = Tween<Offset>(
      begin: _offset,
      end: target,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward().whenComplete(() {
      _isAnimating = false;
      if (onComplete != null) {
        onComplete();
      }
    });
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (_isAnimating) return;
    setState(() {
      _offset += details.delta;
    });
  }

  void _handlePanEnd(DragEndDetails details) {
    if (_isAnimating) return;
    final velocity = details.velocity.pixelsPerSecond.dx;
    final shouldSwipe = _offset.dx.abs() > 120 || velocity.abs() > 800;

    if (shouldSwipe) {
      final direction = _offset.dx >= 0
          ? SwipeDirection.right
          : SwipeDirection.left;
      final targetX = direction == SwipeDirection.right ? 600.0 : -600.0;
      _animateTo(
        Offset(targetX, _offset.dy),
        onComplete: () => widget.onSwiped(direction),
      );
    } else {
      _animateTo(Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rotation = (_offset.dx / 320).clamp(-0.35, 0.35);
        final width = MediaQuery.of(context).size.width;
        final progress = (_offset.dx.abs() / (width * 0.14)).clamp(0.0, 1.0);
        final isDragging = _offset.dx.abs() > 1.0;
        final isRight = _offset.dx >= 0;
        final badgeOffset = (1 - progress) * 20;
        final badgeOpacity = (0.2 + 0.8 * progress).clamp(0.2, 1.0);
        final badgeSize = math.min(constraints.maxWidth * 0.4, 160.0);
        final badgeColor = isRight ? AppPalette.green : AppPalette.red;
        final badgeDark = Color.alphaBlend(
          Colors.black.withOpacity(0.55),
          badgeColor,
        );
        final badgeLight = Color.alphaBlend(
          Colors.black.withOpacity(0.2),
          badgeColor,
        );

        return GestureDetector(
          onPanUpdate: _handlePanUpdate,
          onPanEnd: _handlePanEnd,
          child: Transform.translate(
            offset: _offset,
            child: Transform.rotate(
              angle: rotation,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  widget.child,
                  if (isDragging)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: badgeOpacity,
                          child: Center(
                            child: Transform.translate(
                              offset: Offset(0, badgeOffset),
                              child: Transform.scale(
                                scale: 1.04 + 0.15 * progress,
                                child: SizedBox.square(
                                  dimension: badgeSize,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [badgeDark, badgeLight],
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                      ),
                                      borderRadius: BorderRadius.circular(26),
                                      boxShadow: [
                                        BoxShadow(
                                          color: badgeColor.withOpacity(0.35),
                                          blurRadius: 14,
                                          offset: const Offset(0, 8),
                                        ),
                                      ],
                                    ),
                                    child: Center(
                                      child: Icon(
                                        isRight
                                            ? Icons.thumb_up_alt_rounded
                                            : Icons.thumb_down_alt_rounded,
                                        size: 42,
                                        color: badgeColor.withOpacity(0.9),
                                      ),
                                    ),
                                  ),
                                ),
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
        );
      },
    );
  }
}

class SearchSheet extends StatefulWidget {
  final List<SearchResultData>? sourceResults;
  final String hintText;
  final String startTypingText;
  final String emptyResultsText;
  final ValueChanged<SearchResultData>? onResultTap;

  const SearchSheet({
    super.key,
    this.sourceResults,
    this.hintText = 'Search posts, tags, places',
    this.startTypingText = 'Start typing to load posts...',
    this.emptyResultsText = 'No posts found.',
    this.onResultTap,
  });

  @override
  State<SearchSheet> createState() => _SearchSheetState();
}

class _SearchSheetState extends State<SearchSheet> {
  late final FocusNode _focusNode;
  late final TextEditingController _controller;
  String _query = '';
  List<SearchResultData> _apiResults = _searchResults;
  bool _isLoading = false;
  String? _apiError;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _controller = TextEditingController();
    if (widget.sourceResults == null) {
      unawaited(_loadSearchResults());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      FocusScope.of(context).requestFocus(_focusNode);
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadSearchResults() async {
    setState(() {
      _isLoading = true;
      _apiError = null;
    });
    try {
      final posts = await _circaApi.fetchPosts();
      if (!mounted) return;
      setState(() {
        _apiResults = [
          for (var i = 0; i < posts.length; i++)
            _searchResultFromPost(posts[i], i),
        ];
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _apiResults = _searchResults;
        _isLoading = false;
        _apiError = 'Using local sample posts';
      });
    }
  }

  void _openSearchResult(SearchResultData item) {
    final callback = widget.onResultTap;
    if (callback != null) {
      Navigator.of(context).pop();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        callback(item);
      });
      return;
    }

    if (widget.onResultTap == null && item.id.isNotEmpty) {
      unawaited(_openApiSearchResult(item));
      return;
    }
    final isGig = item.tag.toLowerCase() == 'gig';
    final detail = PostDetailData(
      title: item.title,
      type: item.tag,
      address: 'Location shared in post',
      location: 'Nearby',
      description:
          'Details coming from the original post. Tap Open Post to see the full announcement.',
      rateAmount: isGig ? '\$22' : null,
      rateDetail: isGig ? 'per hour' : null,
      time: 'Active now',
      host: 'Circa Community',
      images: [item.imageUrl],
      authorName: 'Avery Lin',
      authorHandle: '@averylin',
    );
    Navigator.of(context).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openPostDetail(context, detail);
    });
  }

  Future<void> _openApiSearchResult(SearchResultData item) async {
    try {
      final post = await _circaApi.fetchPost(item.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _openPostDetail(context, _detailFromPost(post));
      });
    } catch (_) {
      if (!mounted) return;
      final isGig = item.tag.toLowerCase() == 'gig';
      final detail = PostDetailData(
        title: item.title,
        type: item.tag,
        address: 'Location shared in post',
        location: 'Nearby',
        description:
            'Details coming from the original post. Tap Open Post to see the full announcement.',
        rateAmount: isGig ? '\$22' : null,
        rateDetail: isGig ? 'per hour' : null,
        time: 'Active now',
        host: 'Circa Community',
        images: [item.imageUrl],
        authorName: 'Avery Lin',
        authorHandle: '@averylin',
      );
      Navigator.of(context).pop();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _openPostDetail(context, detail);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sourceResults = widget.sourceResults ?? _apiResults;
    final trimmedQuery = _query.trim().toLowerCase();
    final hasQuery = trimmedQuery.length >= 3;
    final filteredResults = hasQuery
        ? sourceResults
              .where(
                (item) =>
                    item.title.toLowerCase().contains(trimmedQuery) ||
                    item.tag.toLowerCase().contains(trimmedQuery),
              )
              .toList()
        : const <SearchResultData>[];
    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.6,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: const BoxDecoration(gradient: kDrawerGradient),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: GlassPanel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search,
                            size: 18,
                            color: AppPalette.muted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              focusNode: _focusNode,
                              autofocus: true,
                              controller: _controller,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration.collapsed(
                                hintText: widget.hintText,
                                hintStyle: TextStyle(color: AppPalette.muted),
                              ),
                              onChanged: (value) {
                                setState(() {
                                  _query = value;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () => Navigator.of(context).pop(),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFE34B4B),
                                  width: 1.4,
                                ),
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 16,
                                color: Color(0xFFE34B4B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 40),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_isLoading)
                            Text(
                              'Loading posts...',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppPalette.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          else if (!hasQuery)
                            Text(
                              _apiError ?? widget.startTypingText,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppPalette.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          else if (filteredResults.isEmpty)
                            Text(
                              widget.emptyResultsText,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: AppPalette.muted,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          else
                            SearchMasonryGrid(
                              items: filteredResults,
                              onTap: _openSearchResult,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class ExploreSettingsSheet extends StatefulWidget {
  final double radius;
  final bool showNsfw;
  final bool onlyActive;
  final bool includeLiked;
  final String sortMode;
  final Map<String, bool> postTypes;
  final void Function(
    double radius,
    bool showNsfw,
    bool onlyActive,
    bool includeLiked,
    String sortMode,
    Map<String, bool> postTypes,
  )
  onApply;

  const ExploreSettingsSheet({
    super.key,
    required this.radius,
    required this.showNsfw,
    required this.onlyActive,
    required this.includeLiked,
    required this.sortMode,
    required this.postTypes,
    required this.onApply,
  });

  @override
  State<ExploreSettingsSheet> createState() => _ExploreSettingsSheetState();
}

class _ExploreSettingsSheetState extends State<ExploreSettingsSheet> {
  late double _radius;
  late bool _showNsfw;
  late bool _onlyActive;
  late bool _includeLiked;
  late String _sortMode;
  late Map<String, bool> _postTypes;

  @override
  void initState() {
    super.initState();
    _radius = widget.radius;
    _showNsfw = widget.showNsfw;
    _onlyActive = widget.onlyActive;
    _includeLiked = widget.includeLiked;
    _sortMode = widget.sortMode;
    _postTypes = Map<String, bool>.from(widget.postTypes);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dividerColor = Colors.white.withOpacity(0.12);
    final switchBorderColor = dividerColor;
    final switchOutlineColor = MaterialStateProperty.resolveWith<Color?>((
      states,
    ) {
      if (states.contains(MaterialState.selected)) {
        return AppPalette.primary.withOpacity(0.6);
      }
      return switchBorderColor;
    });
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.45,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: const BoxDecoration(gradient: kDrawerGradient),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        Text(
                          'Explore Filters',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          onPressed: () {
                            widget.onApply(
                              _radius,
                              _showNsfw,
                              _onlyActive,
                              _includeLiked,
                              _sortMode,
                              _postTypes,
                            );
                            Navigator.of(context).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            textStyle: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text('Apply'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                      children: [
                        GlassPanel(
                          padding: const EdgeInsets.all(16),
                          borderRadius: BorderRadius.circular(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Radius',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${_radius.round()}mi',
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: AppPalette.muted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              Slider(
                                value: _radius,
                                min: 1,
                                max: 10,
                                divisions: 9,
                                onChanged: (value) {
                                  setState(() {
                                    _radius = value;
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        GlassPanel(
                          padding: const EdgeInsets.all(16),
                          borderRadius: BorderRadius.circular(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Sort Results',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  _FilterChip(
                                    label: 'Closest',
                                    selected: _sortMode == 'Nearby',
                                    onTap: () =>
                                        setState(() => _sortMode = 'Nearby'),
                                  ),
                                  _FilterChip(
                                    label: 'Newest',
                                    selected: _sortMode == 'Newest',
                                    onTap: () =>
                                        setState(() => _sortMode = 'Newest'),
                                  ),
                                  _FilterChip(
                                    label: 'Popular',
                                    selected: _sortMode == 'Popular',
                                    onTap: () =>
                                        setState(() => _sortMode = 'Popular'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        GlassPanel(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 6,
                                  bottom: 10,
                                ),
                                child: Text(
                                  'Show Types',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              ..._mapFilterTypes
                                  .where((type) => type != 'Likes')
                                  .map((type) {
                                    final isEnabled = type == 'NSFW'
                                        ? _showNsfw
                                        : _postTypes[type] ?? true;
                                    final accent = postTypeColor(type);
                                    return Column(
                                      children: [
                                        SwitchListTile(
                                          value: isEnabled,
                                          onChanged: (value) {
                                            setState(() {
                                              if (type == 'NSFW') {
                                                _showNsfw = value;
                                              } else {
                                                _postTypes[type] = value;
                                              }
                                            });
                                          },
                                          contentPadding: EdgeInsets.zero,
                                          title: Row(
                                            children: [
                                              Icon(
                                                postTypeIcon(type),
                                                size: 18,
                                                color: accent,
                                                fill: 1,
                                              ),
                                              const SizedBox(width: 10),
                                              Text(formatPostTypeLabel(type)),
                                            ],
                                          ),
                                          activeColor: AppPalette.primary,
                                          activeTrackColor: AppPalette.primary
                                              .withOpacity(0.3),
                                          inactiveThumbColor: switchBorderColor,
                                          inactiveTrackColor: Colors.white
                                              .withOpacity(0.04),
                                          trackOutlineColor: switchOutlineColor,
                                        ),
                                        if (type != _mapFilterTypes.last)
                                          Divider(
                                            height: 1,
                                            color: dividerColor,
                                          ),
                                      ],
                                    );
                                  }),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white.withOpacity(0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withOpacity(0.2)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppPalette.muted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class MapSettingsSheet extends StatefulWidget {
  final double radius;
  final Map<String, bool> postTypes;
  final void Function(double radius, Map<String, bool> postTypes) onApply;

  const MapSettingsSheet({
    super.key,
    required this.radius,
    required this.postTypes,
    required this.onApply,
  });

  @override
  State<MapSettingsSheet> createState() => _MapSettingsSheetState();
}

class _MapSettingsSheetState extends State<MapSettingsSheet> {
  late double _radius;
  late Map<String, bool> _postTypes;

  @override
  void initState() {
    super.initState();
    _radius = widget.radius;
    _postTypes = Map<String, bool>.from(widget.postTypes);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dividerColor = Colors.white.withOpacity(0.12);
    final switchBorderColor = dividerColor;
    final switchOutlineColor = MaterialStateProperty.resolveWith<Color?>((
      states,
    ) {
      if (states.contains(MaterialState.selected)) {
        return AppPalette.primary.withOpacity(0.6);
      }
      return switchBorderColor;
    });
    return DraggableScrollableSheet(
      initialChildSize: 0.55,
      minChildSize: 0.4,
      maxChildSize: 0.85,
      builder: (context, scrollController) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: const BoxDecoration(gradient: kDrawerGradient),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        Text(
                          'Map Filters',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          onPressed: () {
                            widget.onApply(_radius, _postTypes);
                            Navigator.of(context).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            textStyle: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text('Apply'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                      children: [
                        GlassPanel(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 6,
                                  bottom: 10,
                                ),
                                child: Text(
                                  'Show Types',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              ..._mapFilterTypes.map((type) {
                                final isEnabled = _postTypes[type] ?? true;
                                final accent = postTypeColor(type);
                                return Column(
                                  children: [
                                    SwitchListTile(
                                      value: isEnabled,
                                      onChanged: (value) {
                                        setState(() {
                                          _postTypes[type] = value;
                                        });
                                      },
                                      contentPadding: EdgeInsets.zero,
                                      title: Row(
                                        children: [
                                          Icon(
                                            postTypeIcon(type),
                                            size: 18,
                                            color: accent,
                                            fill: 1,
                                          ),
                                          const SizedBox(width: 10),
                                          Text(formatPostTypeLabel(type)),
                                        ],
                                      ),
                                      activeColor: AppPalette.primary,
                                      activeTrackColor: AppPalette.primary
                                          .withOpacity(0.3),
                                      inactiveThumbColor: switchBorderColor,
                                      inactiveTrackColor: Colors.white
                                          .withOpacity(0.04),
                                      trackOutlineColor: switchOutlineColor,
                                    ),
                                    if (type != _mapFilterTypes.last)
                                      Divider(height: 1, color: dividerColor),
                                  ],
                                );
                              }),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class SearchResultData {
  final String id;
  final String title;
  final String tag;
  final double height;
  final List<Color> gradient;
  final String imageUrl;

  const SearchResultData({
    required this.id,
    required this.title,
    required this.tag,
    required this.height,
    required this.gradient,
    required this.imageUrl,
  });
}

const _searchResults = [
  SearchResultData(
    id: 'public-open-mic-fridays',
    title: 'Open Mic Fridays',
    tag: 'Event',
    height: 180,
    gradient: [Color(0xFF1B1B1B), Color(0xFF0B0B0B)],
    imageUrl: MockImages.openMic,
  ),
  SearchResultData(
    id: 'public-late-night-barista',
    title: 'Late Night Barista',
    tag: 'Gig',
    height: 220,
    gradient: [Color(0xFF2E2416), Color(0xFF100C08)],
    imageUrl: MockImages.barista,
  ),
  SearchResultData(
    id: 'public-lost-cat-near-4th',
    title: 'Lost Cat Near 4th',
    tag: 'Alert',
    height: 200,
    gradient: [Color(0xFF2A2A2A), Color(0xFF0E0E0E)],
    imageUrl: MockImages.cat,
  ),
  SearchResultData(
    id: 'public-vintage-bike-sale',
    title: 'Vintage Bike Sale',
    tag: 'Sale',
    height: 240,
    gradient: [Color(0xFF2B2B2B), Color(0xFF101010)],
    imageUrl: MockImages.bike,
  ),
  SearchResultData(
    id: 'public-community-cleanup',
    title: 'Community Cleanup',
    tag: 'Event',
    height: 190,
    gradient: [Color(0xFF1F1F1F), Color(0xFF0C0C0C)],
    imageUrl: MockImages.cleanup,
  ),
  SearchResultData(
    id: 'public-need-moving-boxes',
    title: 'Need Moving Boxes',
    tag: 'Request',
    height: 210,
    gradient: [Color(0xFF2E2E2E), Color(0xFF111111)],
    imageUrl: MockImages.boxes,
  ),
];

class SearchMasonryGrid extends StatelessWidget {
  final List<SearchResultData> items;
  final ValueChanged<SearchResultData> onTap;

  const SearchMasonryGrid({
    super.key,
    required this.items,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final left = <SearchResultData>[];
    final right = <SearchResultData>[];
    for (var i = 0; i < items.length; i++) {
      if (i.isEven) {
        left.add(items[i]);
      } else {
        right.add(items[i]);
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            children: left
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SearchResultCard(
                      item: item,
                      onTap: () => onTap(item),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            children: right
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SearchResultCard(
                      item: item,
                      onTap: () => onTap(item),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }
}

class SearchResultCard extends StatelessWidget {
  final SearchResultData item;
  final VoidCallback onTap;

  const SearchResultCard({super.key, required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: item.height,
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.network(
                  item.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: item.gradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withOpacity(0.15),
                        Colors.black.withOpacity(0.75),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomLeft,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.65),
                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.tag,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppPalette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MapPostData {
  final String id;
  final String title;
  final String type;
  final String address;
  final String? location;
  final String description;
  final double lat;
  final double lng;
  final String time;
  final String host;
  final List<String> images;
  final String? authorName;
  final String? authorHandle;
  final String? price;
  final String? rateAmount;
  final String? rateDetail;
  final String? phone;
  final String? email;
  final String? chat;

  const MapPostData({
    required this.id,
    required this.title,
    required this.type,
    required this.address,
    this.location,
    required this.description,
    required this.lat,
    required this.lng,
    required this.time,
    required this.host,
    required this.images,
    this.authorName,
    this.authorHandle,
    this.price,
    this.rateAmount,
    this.rateDetail,
    this.phone,
    this.email,
    this.chat,
  });

  PostDetailData toDetailData() {
    return PostDetailData(
      title: title,
      type: type,
      address: address,
      location: location,
      description: description,
      price: price,
      rateAmount: rateAmount,
      rateDetail: rateDetail,
      phone: phone,
      email: email,
      chat: chat,
      time: time,
      host: host,
      images: images,
      authorName: authorName ?? 'Avery Lin',
      authorHandle: authorHandle ?? '@averylin',
    );
  }
}

class PostDetailData {
  final String title;
  final String type;
  final String address;
  final String? location;
  final String description;
  final String? price;
  final String? rateAmount;
  final String? rateDetail;
  final String? phone;
  final String? email;
  final String? chat;
  final String time;
  final String host;
  final List<String> images;
  final String? authorName;
  final String? authorHandle;
  final bool isPreview;
  final bool isOwner;

  const PostDetailData({
    required this.title,
    required this.type,
    required this.address,
    this.location,
    required this.description,
    this.price,
    this.rateAmount,
    this.rateDetail,
    this.phone,
    this.email,
    this.chat,
    required this.time,
    required this.host,
    required this.images,
    this.authorName,
    this.authorHandle,
    this.isPreview = false,
    this.isOwner = false,
  });

  String get authorDisplayName =>
      (authorName != null && authorName!.trim().isNotEmpty)
      ? authorName!
      : host;

  String get authorDisplayHandle {
    final handle = authorHandle?.trim();
    if (handle != null && handle.isNotEmpty) {
      return handle.startsWith('@') ? handle : '@$handle';
    }
    return '@${_handleFromName(authorDisplayName)}';
  }

  bool get isArchived {
    final lower = time.toLowerCase();
    return lower.contains('expired') ||
        lower.contains('archived') ||
        lower.contains('past');
  }
}

const _mapPosts = [
  MapPostData(
    id: 'm1',
    title: 'North Loop Mixer',
    type: 'Event',
    address: '88 Kearny St, San Francisco, CA',
    location: 'Kearny Rooftop Lounge',
    description: 'Live DJ set, rooftop snacks, and local startup teams.',
    lat: 37.7887,
    lng: -122.4041,
    time: 'Fri · 7:00 PM',
    host: 'Alloy Lounge',
    images: [MockImages.art, MockImages.market],
  ),
  MapPostData(
    id: 'm2',
    title: 'Neighborhood Potluck',
    type: 'Event',
    address: '55 Tehama St, San Francisco, CA',
    location: 'SoMa Warehouse Hall',
    description:
        'Bring a dish and meet your neighbors in the warehouse district.',
    lat: 37.7873,
    lng: -122.3967,
    time: 'Sat · 5:30 PM',
    host: 'North Loop Collective',
    images: [MockImages.potluck, MockImages.cleanup],
  ),
  MapPostData(
    id: 'm3',
    title: 'Open Mic at Barley',
    type: 'Event',
    address: '498 11th St, San Francisco, CA',
    location: 'Barley & Grain Stage',
    description: 'Acoustic night with featured local artists.',
    lat: 37.7719,
    lng: -122.4126,
    time: 'Thu · 8:00 PM',
    host: 'Barley & Grain',
    images: [MockImages.openMic],
  ),
  MapPostData(
    id: 'm4',
    title: 'Vintage Bike Sale',
    type: 'Sale',
    address: '1029 Market St, San Francisco, CA',
    location: 'North Loop Vintage Garage',
    description: 'Rare vintage bikes for sale. DM for the listing.',
    lat: 37.7821,
    lng: -122.4102,
    time: 'All week',
    host: 'North Loop Vintage',
    images: [MockImages.bike, MockImages.guitar],
  ),
  MapPostData(
    id: 'm5',
    title: 'Coffee Pop-up',
    type: 'Event',
    address: '1 Ferry Building, San Francisco, CA',
    location: 'Ferry Building Atrium',
    description: 'Single-origin pourovers and pastries in the atrium.',
    lat: 37.7954,
    lng: -122.3937,
    time: 'Today · 10:00 AM',
    host: 'Bright Brew',
    images: [MockImages.coffeeShop, MockImages.barista],
  ),
  MapPostData(
    id: 'm6',
    title: 'Design Studio Open House',
    type: 'Event',
    address: '222 2nd St, San Francisco, CA',
    location: 'Studio Echo HQ',
    description: 'Tour the studio and meet the creative team.',
    lat: 37.7864,
    lng: -122.3997,
    time: 'Sun · 2:00 PM',
    host: 'Studio Echo',
    images: [MockImages.studio, MockImages.art],
  ),
];

const double _mapMarkerBubbleSize = 44;
const double _mapMarkerPointerHeight = 8;
const double _mapMarkerCardWidth = 224;
const double _mapMarkerImageHeight = _mapMarkerCardWidth;
const List<String> _mapFilterTypes = [
  'Likes',
  'General',
  'Event',
  'Sale',
  'Gig',
  'Request',
  'Alert',
  'NSFW',
];
const String _mapFallbackStyleUrl =
    'https://basemaps.cartocdn.com/gl/dark-matter-gl-style/style.json';
const String _mapTileOpenStreetMapDarkStyleBaseUrl =
    'https://api.maptiler.com/maps/openstreetmap-dark/style.json?key=';
const String _mapPostIconPrefix = 'map-post-icon-v3-';
const String _mapPostSelectedIconPrefix = 'map-post-selected-icon-v4-';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const double _selectedPinTargetYFraction = 0.70;
  double _radiusMiles = 10;
  final Map<String, bool> _postTypes = {
    'Likes': true,
    'Event': true,
    'Sale': true,
    'Gig': true,
    'Request': true,
    'Alert': true,
    'General': true,
    'NSFW': false,
  };
  MapLibreMapController? _mapController;
  final Set<String> _markerImageIds = <String>{};
  final Map<String, MapPostData> _postBySymbolId = <String, MapPostData>{};
  List<MapPostData> _posts = List.of(_mapPosts);
  Map<String, MapPostData> _postsById = {
    for (final post in _mapPosts) post.id: post,
  };
  final Map<String, Future<Uint8List?>> _markerPhotoLoads =
      <String, Future<Uint8List?>>{};
  Timer? _recenterLockTimer;
  bool _lockToUser = false;
  MapPostData? _selectedPost;
  bool _styleReady = false;
  double _userLat = 44.9778;
  double _userLng = -93.2650;
  bool _locationResolved = false;
  bool _postsLoading = false;
  String? _postsError;
  double _mapCameraLat = 44.9778;
  double _mapCameraLng = -93.2650;
  double _mapCameraZoom = 14.2;
  int _mapViewVersion = 0;
  Size _mapViewportSize = Size.zero;

  String get _mapStyleUrl {
    const explicitStyle = String.fromEnvironment('MAP_STYLE_URL');
    if (explicitStyle.isNotEmpty) return explicitStyle;
    const mapTilerStyle = String.fromEnvironment('MAPTILER_STYLE_URL');
    if (mapTilerStyle.isNotEmpty) return mapTilerStyle;
    const mapTilerKey = String.fromEnvironment('MAPTILER_API_KEY');
    if (mapTilerKey.isNotEmpty) {
      return '$_mapTileOpenStreetMapDarkStyleBaseUrl$mapTilerKey';
    }
    const protomapsStyle = String.fromEnvironment('PROTOMAPS_STYLE_URL');
    if (protomapsStyle.isNotEmpty) return protomapsStyle;
    const protomapsKey = String.fromEnvironment('PROTOMAPS_API_KEY');
    if (protomapsKey.isNotEmpty) {
      return 'https://api.protomaps.com/styles/v4/dark/en.json?key=$protomapsKey';
    }
    return _mapFallbackStyleUrl;
  }

  @override
  void initState() {
    super.initState();
    _postRefreshTick.addListener(_loadPosts);
    _resolveLocation();
    _primeMarkerPhotoDownloads(_posts);
    unawaited(_loadPosts());
  }

  @override
  void dispose() {
    _recenterLockTimer?.cancel();
    _postRefreshTick.removeListener(_loadPosts);
    final controller = _mapController;
    if (controller != null) {
      controller.onSymbolTapped.remove(_handleSymbolTapped);
    }
    super.dispose();
  }

  Future<void> _loadPosts() async {
    if (!mounted) return;
    setState(() {
      _postsLoading = true;
      _postsError = null;
    });
    try {
      final posts = await _circaApi.fetchPosts(
        lat: _userLat,
        lng: _userLng,
        radiusMiles: _radiusMiles,
      );
      final mapPosts = posts
          .where((post) => post.lat != null && post.lng != null)
          .map(_mapPostFromPost)
          .toList();
      if (!mounted) return;
      setState(() {
        _posts = mapPosts.isEmpty ? List.of(_mapPosts) : mapPosts;
        _postsById = {for (final post in _posts) post.id: post};
        _postsLoading = false;
      });
      _primeMarkerPhotoDownloads(_posts);
      await _syncMapToUser();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _posts = List.of(_mapPosts);
        _postsById = {for (final post in _posts) post.id: post};
        _postsLoading = false;
        _postsError = 'Using local sample posts';
      });
    }
  }

  Future<void> _resolveLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _locationResolved = true;
      await _syncMapToUser();
      return;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _locationResolved = true;
      await _syncMapToUser();
      return;
    }

    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
    if (!mounted) return;
    setState(() {
      _userLat = position.latitude;
      _userLng = position.longitude;
      _locationResolved = true;
    });
    _rebuildMapAt(_userLat, _userLng);
    unawaited(_loadPosts());
    await _syncMapToUser();
  }

  void _rebuildMapAt(double lat, double lng) {
    if (!mounted) return;
    setState(() {
      _mapCameraLat = lat;
      _mapCameraLng = lng;
      _mapViewVersion++;
      _styleReady = false;
      _selectedPost = null;
    });
  }

  Future<void> _onMapCreated(MapLibreMapController mapController) async {
    final previous = _mapController;
    if (previous != null && previous != mapController) {
      previous.onSymbolTapped.remove(_handleSymbolTapped);
    }
    _mapController = mapController;
    mapController.onSymbolTapped.add(_handleSymbolTapped);
    await _syncMapToUser();
  }

  Future<void> _handleStyleLoaded() async {
    if (!mounted) return;
    _styleReady = true;
    _markerImageIds.clear();
    await _updatePostSymbols();
    unawaited(_primeSelectedMarkerImages(_filteredPosts()));
  }

  Future<void> _syncMapToUser() async {
    if (_mapController == null) return;
    await _applyUserBounds();
    if (!_styleReady) return;
    await _updatePostSymbols();
  }

  Future<void> _applyUserBounds() async {
    return;
  }

  Future<void> _recenterOnUser() async {
    if (!_locationResolved) {
      await _resolveLocation();
      if (!mounted) return;
    }
    _startRecenterLock();
    _rebuildMapAt(_userLat, _userLng);
  }

  void _startRecenterLock() {
    _recenterLockTimer?.cancel();
    _lockToUser = true;
    _recenterLockTimer = Timer(const Duration(milliseconds: 1200), () {
      _lockToUser = false;
    });
  }

  void _handleMapIdle() {
    if (_lockToUser) {
      _lockToUser = false;
      _recenterLockTimer?.cancel();
    }
  }

  void _handleMapTap(math.Point<double> point, LatLng coordinates) {
    if (_selectedPost == null) return;
    _clearSelectedPost();
    unawaited(_updatePostSymbols());
  }

  Future<void> _handleSymbolTapped(Symbol symbol) async {
    final mapData = symbol.data;
    final postId = mapData is Map ? mapData['postId']?.toString() : null;
    final selectedFlag = mapData is Map ? mapData['selected']?.toString() : '0';
    final isSelectedSymbol = selectedFlag == '1';
    final post =
        (postId != null ? _postsById[postId] : null) ??
        _postBySymbolId[symbol.id];
    if (post == null) return;

    if (_selectedPost?.id == post.id) {
      if (isSelectedSymbol) {
        _openPostDetail(context, post.toDetailData());
      } else {
        _clearSelectedPost();
        unawaited(_updatePostSymbols());
      }
      return;
    }

    if (!mounted) return;
    setState(() {
      _selectedPost = post;
    });
    unawaited(_centerOnPost(post));
    unawaited(_updatePostSymbols());
  }

  Future<void> _centerOnPost(MapPostData post) async {
    final mapController = _mapController;
    if (mapController == null) return;
    try {
      final viewport = _mapViewportSize;
      if (viewport.width <= 0 || viewport.height <= 0) return;
      final postTipPoint = await mapController.toScreenLocation(
        LatLng(post.lat, post.lng),
      );
      final desiredX = viewport.width / 2;
      final desiredY = viewport.height * _selectedPinTargetYFraction;
      final dx = postTipPoint.x.toDouble() - desiredX;
      final dy = postTipPoint.y.toDouble() - desiredY;
      if (dx.abs() < 0.5 && dy.abs() < 0.5) return;
      await mapController.easeCamera(
        CameraUpdate.scrollBy(dx, dy),
        duration: const Duration(milliseconds: 300),
      );
    } catch (_) {}
  }

  void _clearSelectedPost() {
    if (_selectedPost == null) return;
    setState(() {
      _selectedPost = null;
    });
  }

  List<MapPostData> _filteredPosts() {
    return _posts.where((post) {
      final enabled = _postTypes[post.type];
      if (enabled == null) return true;
      if (!enabled) return false;
      return true;
    }).toList();
  }

  Future<void> _updatePostSymbols() async {
    final mapController = _mapController;
    if (mapController == null || !_styleReady) return;
    var filtered = _filteredPosts();
    final selectedPost = _selectedPost;
    final selectedId = selectedPost?.id;
    if (selectedId != null && !filtered.any((post) => post.id == selectedId)) {
      _clearSelectedPost();
    }
    final activeSelectedId = _selectedPost?.id;
    filtered = List<MapPostData>.from(filtered)
      ..sort((a, b) {
        if (a.id == activeSelectedId) return 1;
        if (b.id == activeSelectedId) return -1;
        return 0;
      });

    await _ensureMarkerImages();
    unawaited(_primeSelectedMarkerImages(filtered));

    await mapController.clearSymbols();
    _postBySymbolId.clear();
    if (filtered.isEmpty) return;
    final symbols = await mapController.addSymbols(
      filtered
          .map(
            (post) => SymbolOptions(
              iconImage:
                  post.id == activeSelectedId &&
                      _markerImageIds.contains(_selectedIconIdForPost(post))
                  ? _selectedIconIdForPost(post)
                  : _iconIdForType(post.type),
              iconAnchor: 'bottom',
              iconSize: 1.0,
              geometry: LatLng(post.lat, post.lng),
              zIndex: post.id == activeSelectedId ? 10000 : 0,
            ),
          )
          .toList(),
      filtered
          .map(
            (post) => <String, String>{
              'postId': post.id,
              'selected': post.id == activeSelectedId ? '1' : '0',
            },
          )
          .toList(),
    );
    await mapController.setSymbolIconAllowOverlap(true);
    for (var i = 0; i < symbols.length && i < filtered.length; i++) {
      _postBySymbolId[symbols[i].id] = filtered[i];
    }
  }

  Future<void> _ensureMarkerImages() async {
    final mapController = _mapController;
    if (mapController == null || !mounted) return;
    final devicePixelRatio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    final types = _posts.map((post) => post.type).toSet();
    for (final type in types) {
      await _ensureTypeMarkerImage(
        mapController: mapController,
        type: type,
        devicePixelRatio: devicePixelRatio,
      );
    }
  }

  Future<void> _primeSelectedMarkerImages(Iterable<MapPostData> posts) async {
    final mapController = _mapController;
    if (mapController == null || !mounted || !_styleReady) return;
    final devicePixelRatio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1;
    final selectedId = _selectedPost?.id;
    final prioritizedPosts = List<MapPostData>.from(posts)
      ..sort((a, b) {
        if (a.id == selectedId) return -1;
        if (b.id == selectedId) return 1;
        return 0;
      });
    var selectedBecameReady = false;

    for (final post in prioritizedPosts) {
      final iconId = _selectedIconIdForPost(post);
      if (_markerImageIds.contains(iconId)) continue;
      await _ensureSelectedMarkerImage(
        mapController: mapController,
        post: post,
        devicePixelRatio: devicePixelRatio,
      );
      if (post.id == selectedId) {
        selectedBecameReady = true;
      }
    }

    if (selectedBecameReady && mounted && _styleReady) {
      await _updatePostSymbols();
    }
  }

  Future<void> _ensureTypeMarkerImage({
    required MapLibreMapController mapController,
    required String type,
    required double devicePixelRatio,
  }) async {
    final iconId = _iconIdForType(type);
    if (_markerImageIds.contains(iconId)) return;
    final imageBytes = await _buildMarkerImage(type, devicePixelRatio);
    try {
      await mapController.addImage(iconId, imageBytes);
    } catch (_) {}
    _markerImageIds.add(iconId);
  }

  Future<void> _ensureSelectedMarkerImage({
    required MapLibreMapController mapController,
    required MapPostData post,
    required double devicePixelRatio,
  }) async {
    final iconId = _selectedIconIdForPost(post);
    if (_markerImageIds.contains(iconId)) return;
    final imageBytes = await _buildSelectedMarkerImage(post, devicePixelRatio);
    try {
      await mapController.addImage(iconId, imageBytes);
    } catch (_) {}
    _markerImageIds.add(iconId);
  }

  String _iconIdForType(String type) {
    final slug = type.trim().toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]+'),
      '-',
    );
    return '$_mapPostIconPrefix$slug';
  }

  String _selectedIconIdForPost(MapPostData post) {
    final slug = post.id.trim().toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]+'),
      '-',
    );
    return '$_mapPostSelectedIconPrefix$slug';
  }

  Future<Uint8List> _buildMarkerImage(
    String type,
    double devicePixelRatio,
  ) async {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(devicePixelRatio, devicePixelRatio);

    final baseColor = postTypeMarkerBubbleColor(type);
    final accent = postTypeColor(type);

    const double radius = 12;
    const double pointerWidth = 14;
    const double borderWidth = 1.6;
    const double borderInset = 0.95;
    final markerPath = _buildUnifiedMarkerPath(
      bubbleSize: _mapMarkerBubbleSize,
      pointerHeight: _mapMarkerPointerHeight,
      radius: radius,
      pointerWidth: pointerWidth,
    );
    final borderPath = _buildUnifiedMarkerPath(
      bubbleSize: _mapMarkerBubbleSize - (borderInset * 2),
      pointerHeight: _mapMarkerPointerHeight,
      radius: math.max(2, radius - borderInset),
      pointerWidth: math.max(4, pointerWidth - (borderInset * 2)),
    ).shift(Offset(borderInset, borderInset));

    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.30)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, _blurSigma(9));
    canvas.save();
    canvas.translate(0, 4);
    canvas.drawPath(markerPath, shadowPaint);
    canvas.restore();

    final fillPaint = Paint()..color = baseColor;
    canvas.drawPath(markerPath, fillPaint);
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth
      ..strokeJoin = StrokeJoin.round
      ..color = postTypeMarkerBorderColor(type);
    canvas.drawPath(borderPath, borderPaint);

    final icon = postTypeIcon(type);
    final textPainter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: 19,
          color: accent,
          fontVariations: const [ui.FontVariation('FILL', 1)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final iconOffset = Offset(
      (_mapMarkerBubbleSize - textPainter.width) / 2,
      (_mapMarkerBubbleSize - textPainter.height) / 2,
    );
    textPainter.paint(canvas, iconOffset);

    final picture = recorder.endRecording();
    final logicalWidth = _mapMarkerBubbleSize.round();
    final logicalHeight = (_mapMarkerBubbleSize + _mapMarkerPointerHeight)
        .round();
    final image = await picture.toImage(
      (logicalWidth * devicePixelRatio).round(),
      (logicalHeight * devicePixelRatio).round(),
    );
    final byteData = await image.toByteData(format: ImageByteFormat.png);
    if (byteData == null) {
      image.dispose();
      throw StateError('Failed to encode marker image.');
    }
    final data = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    image.dispose();
    return data;
  }

  Future<Uint8List> _buildSelectedMarkerImage(
    MapPostData post,
    double devicePixelRatio,
  ) async {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(devicePixelRatio, devicePixelRatio);

    final titlePainter = _buildPreviewTitlePainter(
      post.title,
      _mapMarkerCardWidth - 28,
    );
    const titleTopPadding = 10.0;
    const titleToButtonGap = 6.0;
    const buttonHorizontalPadding = 14.0;
    const buttonBottomPadding = 14.0;
    const buttonHeight = 26.0;
    final bodyHeight =
        titleTopPadding +
        titlePainter.height +
        titleToButtonGap +
        buttonHeight +
        buttonBottomPadding;
    final cardHeight = _mapMarkerImageHeight + bodyHeight;
    final expandedHeight = cardHeight + _mapMarkerPointerHeight;

    const double cornerRadius = 20;
    const double pointerWidth = 20;
    const double borderWidth = 1.5;
    const double borderInset = 1.0;
    final markerPath = _buildPreviewMarkerPath(
      width: _mapMarkerCardWidth,
      cardHeight: cardHeight,
      pointerHeight: _mapMarkerPointerHeight,
      pointerWidth: pointerWidth,
      radius: cornerRadius,
    );
    final borderPath = _buildPreviewMarkerPath(
      width: _mapMarkerCardWidth - (borderInset * 2),
      cardHeight: cardHeight - (borderInset * 2),
      pointerHeight: _mapMarkerPointerHeight,
      pointerWidth: math.max(4, pointerWidth - (borderInset * 2)),
      radius: math.max(2, cornerRadius - borderInset),
    ).shift(Offset(borderInset, borderInset));
    final accent = postTypeColor(post.type);
    final cardColor = Color.alphaBlend(
      accent.withValues(alpha: 0.16),
      const Color(0xFF151A22),
    );
    final bodyColor = Color.alphaBlend(
      accent.withValues(alpha: 0.20),
      const Color(0xFF1A212C),
    );
    final borderColor = Color.alphaBlend(
      accent.withValues(alpha: 0.44),
      Colors.white.withValues(alpha: 0.16),
    );

    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.42)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, _blurSigma(14));
    canvas.save();
    canvas.translate(0, 8);
    canvas.drawPath(markerPath, shadowPaint);
    canvas.restore();

    canvas.drawPath(markerPath, Paint()..color = cardColor);

    final mediaRect = Rect.fromLTWH(
      0,
      0,
      _mapMarkerCardWidth,
      _mapMarkerImageHeight,
    );
    final mediaRRect = RRect.fromRectAndCorners(
      mediaRect,
      topLeft: const Radius.circular(cornerRadius),
      topRight: const Radius.circular(cornerRadius),
    );
    await _drawPreviewMedia(
      canvas: canvas,
      post: post,
      accent: accent,
      mediaRect: mediaRect,
      clipRRect: mediaRRect,
    );
    _drawPreviewTypeLabel(canvas: canvas, type: post.type, accent: accent);

    final bodyRect = Rect.fromLTWH(
      0,
      _mapMarkerImageHeight,
      _mapMarkerCardWidth,
      bodyHeight,
    );
    final bodyRRect = RRect.fromRectAndCorners(
      bodyRect,
      bottomLeft: const Radius.circular(cornerRadius),
      bottomRight: const Radius.circular(cornerRadius),
    );
    canvas.drawRRect(bodyRRect, Paint()..color = bodyColor);

    titlePainter.paint(
      canvas,
      Offset(14, _mapMarkerImageHeight + titleTopPadding),
    );

    final buttonTop =
        _mapMarkerImageHeight +
        titleTopPadding +
        titlePainter.height +
        titleToButtonGap;
    final buttonRect = Rect.fromLTWH(
      buttonHorizontalPadding,
      buttonTop,
      _mapMarkerCardWidth - (buttonHorizontalPadding * 2),
      buttonHeight,
    );
    final buttonRRect = RRect.fromRectAndRadius(
      buttonRect,
      const Radius.circular(12),
    );
    canvas.drawRRect(
      buttonRRect,
      Paint()
        ..color = Color.alphaBlend(
          accent.withValues(alpha: 0.56),
          const Color(0xFF253244),
        ),
    );

    final buttonTextPainter = TextPainter(
      text: const TextSpan(
        text: 'See Post',
        style: TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
      maxLines: 1,
      ellipsis: '...',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: buttonRect.width - 12);
    buttonTextPainter.paint(
      canvas,
      Offset(
        buttonRect.left + (buttonRect.width - buttonTextPainter.width) / 2,
        buttonRect.top + (buttonRect.height - buttonTextPainter.height) / 2,
      ),
    );
    canvas.drawPath(
      borderPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth
        ..strokeJoin = StrokeJoin.round
        ..color = borderColor,
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (_mapMarkerCardWidth * devicePixelRatio).round(),
      (expandedHeight * devicePixelRatio).round(),
    );
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) {
      image.dispose();
      throw StateError('Failed to encode selected marker image.');
    }
    final data = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );
    image.dispose();
    return data;
  }

  Future<void> _drawPreviewMedia({
    required Canvas canvas,
    required MapPostData post,
    required Color accent,
    required Rect mediaRect,
    required RRect clipRRect,
  }) async {
    canvas.save();
    canvas.clipRRect(clipRRect);

    final fallback = LinearGradient(
      colors: [
        Color.alphaBlend(
          accent.withValues(alpha: 0.35),
          const Color(0xFF253241),
        ),
        Color.alphaBlend(
          accent.withValues(alpha: 0.16),
          const Color(0xFF101316),
        ),
      ],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    );
    canvas.drawRect(
      mediaRect,
      Paint()..shader = fallback.createShader(mediaRect),
    );

    final imageUrl = post.images.isNotEmpty ? post.images.first.trim() : '';
    if (imageUrl.isNotEmpty) {
      final imageBytes = await _loadNetworkMarkerImageBytes(imageUrl);
      if (imageBytes != null) {
        try {
          final codec = await instantiateImageCodec(imageBytes);
          final frame = await codec.getNextFrame();
          _paintImageCover(canvas, frame.image, mediaRect);
          frame.image.dispose();
          codec.dispose();
        } catch (_) {}
      }
    }

    canvas.drawRect(
      mediaRect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.black.withValues(alpha: 0.72),
            Colors.black.withValues(alpha: 0.30),
            Colors.black.withValues(alpha: 0.03),
          ],
          stops: const [0.0, 0.46, 0.9],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(mediaRect),
    );
    canvas.restore();
  }

  Future<Uint8List?> _loadNetworkMarkerImageBytes(String imageUrl) async {
    final uri = Uri.tryParse(imageUrl);
    if (uri == null || !uri.hasScheme) return null;
    final existing = _markerPhotoLoads[imageUrl];
    if (existing != null) return existing;
    final future = () async {
      try {
        final byteData = await NetworkAssetBundle(uri).load(uri.toString());
        return byteData.buffer.asUint8List(
          byteData.offsetInBytes,
          byteData.lengthInBytes,
        );
      } catch (_) {
        return null;
      }
    }();
    _markerPhotoLoads[imageUrl] = future;
    return future;
  }

  void _primeMarkerPhotoDownloads(Iterable<MapPostData> posts) {
    for (final post in posts) {
      if (post.images.isEmpty) continue;
      final imageUrl = post.images.first.trim();
      if (imageUrl.isEmpty) continue;
      unawaited(_loadNetworkMarkerImageBytes(imageUrl));
    }
  }

  void _paintImageCover(Canvas canvas, ui.Image image, Rect dstRect) {
    final sourceSize = Size(image.width.toDouble(), image.height.toDouble());
    final fitted = applyBoxFit(BoxFit.cover, sourceSize, dstRect.size);
    final inputRect = Alignment.center.inscribe(
      fitted.source,
      Offset.zero & sourceSize,
    );
    final outputRect = Alignment.center.inscribe(fitted.destination, dstRect);
    canvas.drawImageRect(image, inputRect, outputRect, Paint());
  }

  TextPainter _buildPreviewTitlePainter(String title, double maxWidth) {
    return TextPainter(
      text: TextSpan(
        text: title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
      maxLines: 2,
      ellipsis: '...',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
  }

  void _drawPreviewTypeLabel({
    required Canvas canvas,
    required String type,
    required Color accent,
  }) {
    final typePainter = TextPainter(
      text: TextSpan(
        text: formatPostTypeLabel(type).toUpperCase(),
        style: TextStyle(
          color: accent.withValues(alpha: 0.98),
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.45,
          shadows: [
            Shadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 8),
          ],
        ),
      ),
      maxLines: 1,
      ellipsis: '...',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: _mapMarkerCardWidth - 28);
    typePainter.paint(canvas, const Offset(14, 12));
  }

  Path _buildUnifiedMarkerPath({
    required double bubbleSize,
    required double pointerHeight,
    required double radius,
    required double pointerWidth,
  }) {
    final clampedRadius = math.min(radius, bubbleSize / 2);
    final maxPointerWidth = math.max(0.0, bubbleSize - (clampedRadius * 2));
    final clampedPointerWidth = math.min(pointerWidth, maxPointerWidth);
    final centerX = bubbleSize / 2;
    final halfPointerWidth = clampedPointerWidth / 2;
    final bubbleRect = Rect.fromLTWH(0, 0, bubbleSize, bubbleSize);
    final bubblePath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(bubbleRect, Radius.circular(clampedRadius)),
      );
    final pointerPath = Path()
      ..moveTo(centerX - halfPointerWidth, bubbleSize)
      ..lineTo(centerX, bubbleSize + pointerHeight)
      ..lineTo(centerX + halfPointerWidth, bubbleSize)
      ..close();
    return Path.combine(PathOperation.union, bubblePath, pointerPath);
  }

  Path _buildPreviewMarkerPath({
    required double width,
    required double cardHeight,
    required double pointerHeight,
    required double pointerWidth,
    required double radius,
  }) {
    final clampedRadius = math.min(radius, math.min(width / 2, cardHeight / 2));
    final maxPointerWidth = math.max(0.0, width - (clampedRadius * 2));
    final clampedPointerWidth = math.min(pointerWidth, maxPointerWidth);
    final centerX = width / 2;
    final halfPointerWidth = clampedPointerWidth / 2;
    final cardPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, width, cardHeight),
          Radius.circular(clampedRadius),
        ),
      );
    final pointerPath = Path()
      ..moveTo(centerX - halfPointerWidth, cardHeight)
      ..lineTo(centerX, cardHeight + pointerHeight)
      ..lineTo(centerX + halfPointerWidth, cardHeight)
      ..close();
    return Path.combine(PathOperation.union, cardPath, pointerPath);
  }

  double _blurSigma(double radius) => radius * 0.57735 + 0.5;

  LatLngBounds _boundsForMiles(
    double latitude,
    double longitude,
    double miles,
  ) {
    final latRadians = latitude * math.pi / 180;
    final latDelta = miles / 69.0;
    final lonDelta = miles / (69.0 * math.cos(latRadians)).abs();
    return LatLngBounds(
      southwest: LatLng(latitude - latDelta, longitude - lonDelta),
      northeast: LatLng(latitude + latDelta, longitude + lonDelta),
    );
  }

  void _openMapSettings() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => MapSettingsSheet(
        radius: _radiusMiles,
        postTypes: _postTypes,
        onApply: (radius, postTypes) async {
          setState(() {
            _radiusMiles = radius;
            _postTypes
              ..clear()
              ..addAll(postTypes);
          });
          unawaited(_loadPosts());
          await _syncMapToUser();
        },
      ),
    );
  }

  void _openSearch(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const SearchSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: 'Map',
      actions: [
        GlassIconButton(
          icon: Symbols.search_rounded,
          onTap: () => _openSearch(context),
        ),
        GlassIconButton(
          icon: Symbols.settings_rounded,
          onTap: _openMapSettings,
        ),
      ],
      bodyPadding: screenBodyPadding(
        context,
        top: 12,
        bottom: kScreenHorizontalPadding,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    _mapViewportSize = constraints.biggest;
                    return MapLibreMap(
                      key: ValueKey('maplibre-map-$_mapViewVersion'),
                      styleString: _mapStyleUrl,
                      initialCameraPosition: CameraPosition(
                        target: LatLng(_mapCameraLat, _mapCameraLng),
                        zoom: _mapCameraZoom,
                      ),
                      minMaxZoomPreference: const MinMaxZoomPreference(10, 16),
                      cameraTargetBounds: CameraTargetBounds.unbounded,
                      rotateGesturesEnabled: false,
                      tiltGesturesEnabled: false,
                      myLocationEnabled: false,
                      trackCameraPosition: true,
                      onMapCreated: _onMapCreated,
                      onStyleLoadedCallback: _handleStyleLoaded,
                      onMapIdle: _handleMapIdle,
                      onMapClick: _handleMapTap,
                      attributionButtonPosition:
                          AttributionButtonPosition.bottomLeft,
                      logoViewPosition: LogoViewPosition.bottomLeft,
                      logoEnabled: false,
                      attributionButtonMargins: const math.Point(8, 8),
                      logoViewMargins: const math.Point(8, 8),
                      compassEnabled: false,
                      foregroundLoadColor: Colors.transparent,
                    );
                  },
                ),
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: _buildMapControlButton(
                    icon: Icons.my_location,
                    onTap: _recenterOnUser,
                  ),
                ),
              ],
            ),
          ),
          if (!_locationResolved)
            Positioned(
              top: 20,
              left: 14,
              right: 14,
              child: GlassPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                borderRadius: BorderRadius.circular(16),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(AppPalette.primary),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Finding your location...',
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: AppPalette.muted),
                    ),
                  ],
                ),
              ),
            ),
          if (_postsLoading || _postsError != null)
            Positioned(
              top: _locationResolved ? 20 : 72,
              left: 14,
              right: 14,
              child: GlassPanel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                borderRadius: BorderRadius.circular(16),
                child: Row(
                  children: [
                    if (_postsLoading) ...[
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(
                            AppPalette.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Text(
                      _postsLoading ? 'Loading posts...' : _postsError!,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: AppPalette.muted),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMapControlButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Icon(icon, color: Colors.white),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  final String label;
  final Color color;

  const _TagPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: color.withOpacity(0.16),
        border: Border.all(color: color.withOpacity(0.6)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

final ValueNotifier<PostDetailData?> _activePostDetail = ValueNotifier(null);

void _openPostDetail(BuildContext context, PostDetailData post) {
  _activePostDetail.value = post;
}

void _openAuthorProfileSheet(BuildContext context, PostDetailData post) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => AuthorProfileSheet(
      name: post.authorDisplayName,
      handle: post.authorDisplayHandle,
    ),
  );
}

class MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.white.withOpacity(0.06)
      ..strokeWidth = 1;
    const spacing = 36.0;

    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    final pathPaint = Paint()
      ..color = AppPalette.primary.withOpacity(0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final path = Path()
      ..moveTo(size.width * 0.1, size.height * 0.25)
      ..quadraticBezierTo(
        size.width * 0.4,
        size.height * 0.2,
        size.width * 0.6,
        size.height * 0.35,
      )
      ..quadraticBezierTo(
        size.width * 0.8,
        size.height * 0.5,
        size.width * 0.65,
        size.height * 0.7,
      )
      ..quadraticBezierTo(
        size.width * 0.45,
        size.height * 0.9,
        size.width * 0.2,
        size.height * 0.75,
      );

    canvas.drawPath(path, pathPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class PostDetailScreen extends StatefulWidget {
  final PostDetailData post;
  final VoidCallback onClose;

  const PostDetailScreen({
    super.key,
    required this.post,
    required this.onClose,
  });

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  bool _isLiked = false;
  int _activeImageIndex = 0;
  late final PageController _imagePagerController;

  @override
  void initState() {
    super.initState();
    _imagePagerController = PageController(initialPage: _activeImageIndex);
  }

  @override
  void dispose() {
    _imagePagerController.dispose();
    super.dispose();
  }

  Future<void> _openFullscreenGallery(
    List<String> imageUrls,
    int initialIndex,
  ) async {
    if (imageUrls.isEmpty) return;
    final maxIndex = imageUrls.length - 1;
    final safeInitialIndex = initialIndex.clamp(0, maxIndex).toInt();
    final viewedIndex = await Navigator.of(context).push<int>(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            FullScreenGalleryView(
              images: imageUrls,
              initialIndex: safeInitialIndex,
              title: widget.post.title,
            ),
        transitionDuration: const Duration(milliseconds: 220),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curve = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(opacity: curve, child: child);
        },
      ),
    );
    if (!mounted || viewedIndex == null) return;
    final clampedIndex = viewedIndex.clamp(0, maxIndex).toInt();
    if (_activeImageIndex == clampedIndex) return;
    setState(() {
      _activeImageIndex = clampedIndex;
    });
    if (_imagePagerController.hasClients) {
      _imagePagerController.animateToPage(
        clampedIndex,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void didUpdateWidget(covariant PostDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.post, widget.post)) {
      _activeImageIndex = 0;
      return;
    }
    final maxIndex = math.max(0, widget.post.images.length - 1);
    if (_activeImageIndex > maxIndex) {
      _activeImageIndex = maxIndex;
    }
  }

  Future<void> _confirmDelete(PostDetailData post) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return AlertDialog(
          backgroundColor: AppPalette.panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Delete post?',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            'This will permanently delete your post.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppPalette.muted,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppPalette.red),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (shouldDelete == true) {
      widget.onClose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final post = widget.post;
    final imageUrls = post.images;
    final hasImages = imageUrls.isNotEmpty;
    final showImagePagerDots = hasImages && imageUrls.length > 1;
    final activeImageIndex = imageUrls.isEmpty
        ? 0
        : math.min(_activeImageIndex, imageUrls.length - 1);
    final locationName = post.location?.trim() ?? '';
    final addressText = post.address.trim();
    final lowerAddress = addressText.toLowerCase();
    final isPlaceholderAddress =
        lowerAddress.contains('shared in post') ||
        lowerAddress.contains('address shared') ||
        lowerAddress.contains('location shared');
    final hasLocationData =
        locationName.isNotEmpty ||
        (addressText.isNotEmpty && !isPlaceholderAddress);
    final locationText = locationName.isNotEmpty ? locationName : addressText;
    final showAddressLine =
        locationName.isNotEmpty &&
        addressText.isNotEmpty &&
        !isPlaceholderAddress;
    final priceText = post.price?.trim() ?? '';
    final hasPrice = priceText.isNotEmpty;
    final rateAmountText = post.rateAmount?.trim() ?? '';
    final rateDetailText = post.rateDetail?.trim() ?? '';
    final hasRate =
        post.type.toLowerCase() == 'gig' && rateAmountText.isNotEmpty;
    final phoneText = post.phone?.trim() ?? '';
    final emailText = post.email?.trim() ?? '';
    final chatText = post.chat?.trim() ?? '';
    final hasContact =
        phoneText.isNotEmpty || emailText.isNotEmpty || chatText.isNotEmpty;
    Widget buildContactRow(IconData icon, String text) {
      return Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppPalette.primary.withOpacity(0.18),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppPalette.primary.withOpacity(0.4)),
            ),
            child: Icon(icon, color: AppPalette.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    }

    final timeText = post.time.trim();
    final lowerTime = timeText.toLowerCase();
    final isNonTimeStatus =
        lowerTime.isEmpty ||
        lowerTime == 'active now' ||
        lowerTime == 'liked' ||
        lowerTime == 'expired' ||
        lowerTime == 'archived' ||
        lowerTime == 'past';
    final hasTime = !isNonTimeStatus;
    final timeParts = hasTime ? timeText.split('·') : const <String>[];
    final dateText = timeParts.isNotEmpty
        ? timeParts.first.trim()
        : (hasTime ? timeText : '');
    final timeDetailText = timeParts.length > 1
        ? timeParts.sublist(1).join('·').trim()
        : '';
    const double drawerOverlap = 18;
    final imageCards = [
      [AppPalette.primary.withOpacity(0.25), Colors.black.withOpacity(0.65)],
      [const Color(0xFF2B2B2B), const Color(0xFF0B0B0B)],
      [const Color(0xFF3A2E18), const Color(0xFF110C06)],
    ];
    return Scaffold(
      backgroundColor: AppPalette.background,
      body: Stack(
        children: [
          const AmbientBackground(),
          const BottomScrim(),
          SafeArea(
            bottom: false,
            child: Stack(
              children: [
                SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AspectRatio(
                        aspectRatio: 1,
                        child: Stack(
                          children: [
                            PageView.builder(
                              controller: _imagePagerController,
                              itemCount: hasImages
                                  ? imageUrls.length
                                  : imageCards.length,
                              onPageChanged: (index) {
                                if (_activeImageIndex == index) return;
                                setState(() {
                                  _activeImageIndex = index;
                                });
                              },
                              itemBuilder: (context, index) {
                                final gradient =
                                    imageCards[index % imageCards.length];
                                return Stack(
                                  children: [
                                    Positioned.fill(
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: hasImages
                                            ? () => _openFullscreenGallery(
                                                imageUrls,
                                                index,
                                              )
                                            : null,
                                        child: hasImages
                                            ? Image.network(
                                                imageUrls[index],
                                                fit: BoxFit.cover,
                                                errorBuilder:
                                                    (
                                                      context,
                                                      error,
                                                      stackTrace,
                                                    ) => Container(
                                                      decoration: BoxDecoration(
                                                        gradient:
                                                            LinearGradient(
                                                              colors: gradient,
                                                              begin: Alignment
                                                                  .topLeft,
                                                              end: Alignment
                                                                  .bottomRight,
                                                            ),
                                                      ),
                                                    ),
                                              )
                                            : Container(
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    colors: gradient,
                                                    begin: Alignment.topLeft,
                                                    end: Alignment.bottomRight,
                                                  ),
                                                ),
                                              ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            if (showImagePagerDots)
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 22,
                                child: IgnorePointer(
                                  child: Center(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.44),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: Colors.white.withOpacity(0.16),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: List.generate(
                                          imageUrls.length,
                                          (index) {
                                            final isActive =
                                                index == activeImageIndex;
                                            return AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 180,
                                              ),
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 3,
                                                  ),
                                              width: isActive ? 8 : 6,
                                              height: isActive ? 8 : 6,
                                              decoration: BoxDecoration(
                                                color: isActive
                                                    ? Colors.white
                                                    : const Color(0xFF8E8E8E),
                                                shape: BoxShape.circle,
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 0),
                      Transform.translate(
                        offset: const Offset(0, -drawerOverlap),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFF1E1E1E), Color(0xFF050505)],
                            ),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.12),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              kScreenHorizontalPadding,
                              18,
                              kScreenHorizontalPadding,
                              24,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                GlassPanel(
                                  padding: const EdgeInsets.all(16),
                                  borderRadius: BorderRadius.circular(24),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  post.title,
                                                  style: theme
                                                      .textTheme
                                                      .headlineSmall
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  post.description,
                                                  style: theme
                                                      .textTheme
                                                      .bodyMedium,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Column(
                                            children: [
                                              GlassIconButton(
                                                icon: Symbols.favorite_rounded,
                                                fill: _isLiked ? 1 : 0,
                                                color: _isLiked
                                                    ? AppPalette.rose
                                                    : null,
                                                onTap: () {
                                                  setState(() {
                                                    _isLiked = !_isLiked;
                                                  });
                                                },
                                              ),
                                              const SizedBox(height: 10),
                                              GlassIconButton(
                                                icon: Symbols.ios_share_rounded,
                                                onTap: () {},
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if (hasRate) ...[
                                  GlassPanel(
                                    padding: const EdgeInsets.all(16),
                                    borderRadius: BorderRadius.circular(22),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: AppPalette.primary
                                                .withOpacity(0.18),
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color: AppPalette.primary
                                                  .withOpacity(0.4),
                                            ),
                                          ),
                                          child: const Icon(
                                            Symbols.payments_rounded,
                                            color: AppPalette.primary,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                rateAmountText,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: theme
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                              if (rateDetailText.isNotEmpty)
                                                Text(
                                                  rateDetailText,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: theme
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        color: AppPalette.muted,
                                                      ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                if (hasTime && dateText.isNotEmpty) ...[
                                  GlassPanel(
                                    padding: const EdgeInsets.all(16),
                                    borderRadius: BorderRadius.circular(22),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: AppPalette.primary
                                                .withOpacity(0.18),
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color: AppPalette.primary
                                                  .withOpacity(0.4),
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.event_rounded,
                                            color: AppPalette.primary,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                dateText,
                                                style: theme
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                              if (timeDetailText.isNotEmpty)
                                                Text(
                                                  timeDetailText,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: theme
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        color: AppPalette.muted,
                                                      ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Icon(
                                          Icons.arrow_outward_rounded,
                                          color: AppPalette.muted,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                if (hasPrice) ...[
                                  GlassPanel(
                                    padding: const EdgeInsets.all(16),
                                    borderRadius: BorderRadius.circular(22),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: AppPalette.primary
                                                .withOpacity(0.18),
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color: AppPalette.primary
                                                  .withOpacity(0.4),
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.attach_money_rounded,
                                            color: AppPalette.primary,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            priceText,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                if (hasContact) ...[
                                  GlassPanel(
                                    padding: const EdgeInsets.all(16),
                                    borderRadius: BorderRadius.circular(22),
                                    child: Column(
                                      children: [
                                        if (phoneText.isNotEmpty)
                                          buildContactRow(
                                            Icons.phone_rounded,
                                            phoneText,
                                          ),
                                        if (phoneText.isNotEmpty &&
                                            (emailText.isNotEmpty ||
                                                chatText.isNotEmpty))
                                          const SizedBox(height: 12),
                                        if (emailText.isNotEmpty)
                                          buildContactRow(
                                            Icons.mail_rounded,
                                            emailText,
                                          ),
                                        if (emailText.isNotEmpty &&
                                            chatText.isNotEmpty)
                                          const SizedBox(height: 12),
                                        if (chatText.isNotEmpty)
                                          buildContactRow(
                                            Icons.chat_bubble_rounded,
                                            chatText,
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                if (hasLocationData) ...[
                                  GlassPanel(
                                    padding: const EdgeInsets.all(16),
                                    borderRadius: BorderRadius.circular(22),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: AppPalette.primary
                                                .withOpacity(0.18),
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color: AppPalette.primary
                                                  .withOpacity(0.4),
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.location_on_rounded,
                                            color: AppPalette.primary,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                locationText,
                                                style: theme
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                              if (showAddressLine)
                                                Text(
                                                  addressText,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: theme
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        color: AppPalette.muted,
                                                      ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Icon(
                                          Icons.arrow_outward_rounded,
                                          color: AppPalette.muted,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                InkWell(
                                  onTap: () =>
                                      _openAuthorProfileSheet(context, post),
                                  borderRadius: BorderRadius.circular(22),
                                  child: GlassPanel(
                                    padding: const EdgeInsets.all(16),
                                    borderRadius: BorderRadius.circular(22),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color: Colors.white.withOpacity(
                                                0.12,
                                              ),
                                              width: 1,
                                            ),
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            child: Image.network(
                                              MockImages.profile,
                                              fit: BoxFit.cover,
                                              errorBuilder:
                                                  (
                                                    context,
                                                    error,
                                                    stackTrace,
                                                  ) => const Icon(
                                                    Icons.person,
                                                    color:
                                                        AppPalette.background,
                                                  ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                post.authorDisplayName,
                                                style: theme
                                                    .textTheme
                                                    .titleSmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                post.authorDisplayHandle,
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                      color: AppPalette.muted,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              'View',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color: AppPalette.muted,
                                                  ),
                                            ),
                                            const SizedBox(width: 6),
                                            const Icon(
                                              Icons.chevron_right,
                                              color: AppPalette.muted,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (post.isOwner) ...[
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: () => _confirmDelete(post),
                          borderRadius: BorderRadius.circular(22),
                          child: GlassPanel(
                            color: AppPalette.red.withOpacity(0.12),
                            padding: const EdgeInsets.all(16),
                            borderRadius: BorderRadius.circular(22),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppPalette.red.withOpacity(0.18),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppPalette.red.withOpacity(0.5),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.delete_rounded,
                                    color: AppPalette.red,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Delete Post',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppPalette.red,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right,
                                  color: AppPalette.red,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 140,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withOpacity(0.8),
                            Colors.black.withOpacity(0.0),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: kScreenHorizontalPadding,
                  right: kScreenHorizontalPadding,
                  top: 16,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        constraints: const BoxConstraints(minHeight: 46),
                        decoration: BoxDecoration(
                          gradient: postTypeTileGradient(post.type),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.16),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              postTypeIcon(post.type),
                              size: 18,
                              color: post.type.toLowerCase() == 'general'
                                  ? Colors.white
                                  : postTypeColor(post.type),
                              fill: 1,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              post.type,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (post.isPreview) ...[
                        SizedBox(
                          height: 46,
                          child: GlassPanel(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            borderRadius: BorderRadius.circular(16),
                            child: Center(
                              child: Text(
                                'Preview',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: AppPalette.gold,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      GlassIconButton(
                        icon: Symbols.close_rounded,
                        onTap: widget.onClose,
                      ),
                    ],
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

class FullScreenGalleryView extends StatefulWidget {
  final List<String> images;
  final int initialIndex;
  final String title;

  const FullScreenGalleryView({
    super.key,
    required this.images,
    required this.initialIndex,
    required this.title,
  });

  @override
  State<FullScreenGalleryView> createState() => _FullScreenGalleryViewState();
}

class _FullScreenGalleryViewState extends State<FullScreenGalleryView> {
  late final PageController _pageController;
  late int _activeIndex;

  @override
  void initState() {
    super.initState();
    final maxIndex = math.max(0, widget.images.length - 1);
    _activeIndex = widget.initialIndex.clamp(0, maxIndex).toInt();
    _pageController = PageController(initialPage: _activeIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _close() {
    Navigator.of(context).pop(_activeIndex);
  }

  @override
  Widget build(BuildContext context) {
    final showImagePagerDots = widget.images.length > 1;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _close();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            children: [
              PageView.builder(
                controller: _pageController,
                itemCount: widget.images.length,
                onPageChanged: (index) {
                  if (_activeIndex == index) return;
                  setState(() {
                    _activeIndex = index;
                  });
                },
                itemBuilder: (context, index) {
                  return ColoredBox(
                    color: Colors.black,
                    child: SizedBox.expand(
                      child: Image.network(
                        widget.images[index],
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) =>
                            const Center(
                              child: Icon(
                                Icons.broken_image_rounded,
                                size: 40,
                                color: AppPalette.muted,
                              ),
                            ),
                      ),
                    ),
                  );
                },
              ),
              Positioned(
                top: 10,
                left: 10,
                right: 10,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.45),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withOpacity(0.18),
                        ),
                      ),
                      child: IconButton(
                        onPressed: _close,
                        tooltip: 'Collapse fullscreen',
                        icon: const Icon(
                          Icons.fullscreen_exit_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (showImagePagerDots)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 20,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.16),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(widget.images.length, (
                            index,
                          ) {
                            final isActive = index == _activeIndex;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: isActive ? 8 : 6,
                              height: isActive ? 8 : 6,
                              decoration: BoxDecoration(
                                color: isActive
                                    ? Colors.white
                                    : const Color(0xFF8E8E8E),
                                shape: BoxShape.circle,
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AuthorProfileSheet extends StatefulWidget {
  final String name;
  final String handle;

  const AuthorProfileSheet({
    super.key,
    required this.name,
    required this.handle,
  });

  @override
  State<AuthorProfileSheet> createState() => _AuthorProfileSheetState();
}

class _AuthorProfileSheetState extends State<AuthorProfileSheet> {
  int _segment = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final posts = _segment == 0 ? _profilePostsActive : _profilePostsPast;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.6,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: const BoxDecoration(gradient: kDrawerGradient),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                      physics: const BouncingScrollPhysics(),
                      children: [
                        GlassPanel(
                          padding: const EdgeInsets.all(16),
                          borderRadius: BorderRadius.circular(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 64,
                                    height: 64,
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.12),
                                        width: 1,
                                      ),
                                    ),
                                    child: ClipOval(
                                      child: Image.network(
                                        MockImages.profile,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                const Icon(
                                                  Icons.person,
                                                  color: AppPalette.background,
                                                ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          widget.name,
                                          style: theme.textTheme.titleLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        Text(
                                          widget.handle,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                color: AppPalette.muted,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: const [
                                  StatPill(
                                    label: '6 Posts',
                                    color: AppPalette.primary,
                                    icon: Symbols.post_rounded,
                                  ),
                                  StatPill(
                                    label: '14 Likes',
                                    color: AppPalette.rose,
                                    icon: Symbols.favorite_rounded,
                                  ),
                                  StatPill(
                                    label: 'Jan 2026',
                                    color: AppPalette.blue,
                                    icon: Symbols.person_add_alt_rounded,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        SegmentedControl(
                          labels: const ['Active Posts', 'Past Posts'],
                          selectedIndex: _segment,
                          onChanged: (index) {
                            setState(() {
                              _segment = index;
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        ...List.generate(posts.length, (index) {
                          final post = posts[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: GestureDetector(
                              onTap: () =>
                                  _showStatus(context, 'Opening ${post.title}'),
                              child: LikeTile(like: post),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 76,
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: AppPalette.muted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class PulsePin extends StatefulWidget {
  final String label;
  final Color color;

  const PulsePin({super.key, required this.label, required this.color});

  @override
  State<PulsePin> createState() => _PulsePinState();
}

class _PulsePinState extends State<PulsePin>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final value = _controller.value;
            final opacity = (1 - value).clamp(0.0, 1.0);
            return Container(
              width: 42 + 18 * value,
              height: 42 + 18 * value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withOpacity(0.15 * opacity),
                border: Border.all(
                  color: widget.color.withOpacity(0.4 * opacity),
                  width: 1,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: widget.color.withOpacity(0.9),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: widget.color.withOpacity(0.4),
                blurRadius: 14,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Text(
            widget.label,
            style: const TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class PostScreen extends StatefulWidget {
  final bool isActive;
  final VoidCallback onCancel;
  final String initialPostType;
  final ValueChanged<String>? onPostTypeChanged;

  const PostScreen({
    super.key,
    required this.isActive,
    required this.onCancel,
    required this.initialPostType,
    this.onPostTypeChanged,
  });

  @override
  State<PostScreen> createState() => _PostScreenState();
}

class _PostScreenState extends State<PostScreen>
    with SingleTickerProviderStateMixin {
  static const int _defaultExpiryDays = 7;
  bool get _canChangeExpiry => false;

  int _expiryDays = _defaultExpiryDays;
  late String _selectedPostType;
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _rateAmountController;
  late final TextEditingController _rateDetailController;
  late final TextEditingController _timingController;
  late final TextEditingController _requestBudgetController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _chatController;
  late final AnimationController _entryController;
  late final Animation<double> _entryFade;
  late final Animation<Offset> _entrySlide;
  late final Animation<double> _entryScale;
  bool _isPublishing = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _descriptionController = TextEditingController();
    _priceController = TextEditingController();
    _rateAmountController = TextEditingController();
    _rateDetailController = TextEditingController();
    _timingController = TextEditingController();
    _requestBudgetController = TextEditingController();
    _phoneController = TextEditingController();
    _emailController = TextEditingController();
    _chatController = TextEditingController();
    _selectedPostType = widget.initialPostType;
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 220),
    );
    final curved = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _entryFade = curved;
    _entrySlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(curved);
    _entryScale = Tween<double>(begin: 0.98, end: 1).animate(curved);
    _entryController.value = widget.isActive ? 1 : 0;
  }

  @override
  void didUpdateWidget(covariant PostScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialPostType != oldWidget.initialPostType) {
      _selectedPostType = widget.initialPostType;
    }
    if (widget.isActive && !oldWidget.isActive) {
      _entryController.forward(from: 0);
    } else if (!widget.isActive && oldWidget.isActive) {
      _entryController.value = 0;
    }
  }

  @override
  void dispose() {
    _entryController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _rateAmountController.dispose();
    _rateDetailController.dispose();
    _timingController.dispose();
    _requestBudgetController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _chatController.dispose();
    super.dispose();
  }

  void _resetDraft() {
    setState(() {
      _expiryDays = _defaultExpiryDays;
      _selectedPostType = widget.initialPostType;
    });
    _titleController.clear();
    _descriptionController.clear();
    _priceController.clear();
    _rateAmountController.clear();
    _rateDetailController.clear();
    _timingController.clear();
    _requestBudgetController.clear();
    _phoneController.clear();
    _emailController.clear();
    _chatController.clear();
  }

  void _decrementExpiryDays() {
    if (!_canChangeExpiry || _expiryDays <= 1) return;
    setState(() {
      _expiryDays -= 1;
    });
  }

  void _incrementExpiryDays() {
    if (!_canChangeExpiry || _expiryDays >= 30) return;
    setState(() {
      _expiryDays += 1;
    });
  }

  void _handleUpgradeTap() {
    _showStatus(context, 'Upgrade options coming soon');
  }

  Widget _buildExpiryStepperButton({
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: enabled ? 0.14 : 0.07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Colors.white.withValues(alpha: enabled ? 0.26 : 0.12),
            ),
          ),
          child: Icon(
            icon,
            size: 20,
            color: enabled ? Colors.white : AppPalette.muted,
          ),
        ),
      ),
    );
  }

  Widget _buildExpiryUpgradeButton() {
    return GestureDetector(
      onTap: _handleUpgradeTap,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFE7BE7A), Color(0xFFC99344)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppPalette.gold.withValues(alpha: 0.92)),
          boxShadow: [
            BoxShadow(
              color: AppPalette.gold.withValues(alpha: 0.26),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.workspace_premium_rounded,
              size: 15,
              color: Color(0xFF2B1B05),
            ),
            SizedBox(width: 5),
            Text(
              'Upgrade',
              style: TextStyle(
                color: Color(0xFF2B1B05),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleCancel() async {
    if (_entryController.status != AnimationStatus.reverse && widget.isActive) {
      await _entryController.reverse(from: _entryController.value);
    }
    if (!mounted) return;
    _resetDraft();
    widget.onCancel();
  }

  Future<void> _handlePostTypeChange() async {
    final selected = await showPostTypeSheet(
      context,
      selectedTitle: _selectedPostType,
      highlightSelection: true,
    );
    if (selected == null) return;
    setState(() {
      _selectedPostType = selected.title;
    });
    widget.onPostTypeChanged?.call(_selectedPostType);
  }

  bool get _isSaleType => _selectedPostType.toLowerCase() == 'sale';
  bool get _isGigType => _selectedPostType.toLowerCase() == 'gig';
  bool get _isEventType => _selectedPostType.toLowerCase() == 'event';
  bool get _isRequestType => _selectedPostType.toLowerCase() == 'request';
  bool get _isAlertType => _selectedPostType.toLowerCase() == 'alert';
  bool get _showsContactFields =>
      _isSaleType || _isGigType || _isRequestType || _isAlertType;

  String? _nonEmptyOrNull(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Widget _buildTypeSpecificPanel(
    BuildContext context, {
    required String title,
    required List<Widget> children,
  }) {
    final theme = Theme.of(context);
    return GlassPanel(
      padding: const EdgeInsets.all(14),
      borderRadius: BorderRadius.circular(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  List<Widget> _buildTypeSpecificFields(BuildContext context) {
    final widgets = <Widget>[];
    void addPanel(Widget panel) {
      if (widgets.isNotEmpty) {
        widgets.add(const SizedBox(height: 14));
      }
      widgets.add(panel);
    }

    if (_isSaleType) {
      addPanel(
        _buildTypeSpecificPanel(
          context,
          title: 'Sale Details',
          children: [
            GlassTextField(
              hint: 'Price (e.g. \$40)',
              controller: _priceController,
            ),
          ],
        ),
      );
    }

    if (_isGigType) {
      addPanel(
        _buildTypeSpecificPanel(
          context,
          title: 'Gig Details',
          children: [
            GlassTextField(
              hint: 'Rate amount (e.g. \$22)',
              controller: _rateAmountController,
            ),
            const SizedBox(height: 10),
            GlassTextField(
              hint: 'Rate detail (e.g. per hour)',
              controller: _rateDetailController,
            ),
          ],
        ),
      );
    }

    if (_isEventType) {
      addPanel(
        _buildTypeSpecificPanel(
          context,
          title: 'Event Details',
          children: [
            GlassTextField(
              hint: 'Event date & time',
              controller: _timingController,
            ),
          ],
        ),
      );
    }

    if (_isRequestType) {
      addPanel(
        _buildTypeSpecificPanel(
          context,
          title: 'Request Details',
          children: [
            GlassTextField(
              hint: 'Budget (optional)',
              controller: _requestBudgetController,
            ),
          ],
        ),
      );
    }

    if (_isAlertType) {
      addPanel(
        _buildTypeSpecificPanel(
          context,
          title: 'Alert Details',
          children: [
            GlassTextField(
              hint: 'Alert timing (optional)',
              controller: _timingController,
            ),
          ],
        ),
      );
    }

    if (_showsContactFields) {
      addPanel(
        _buildTypeSpecificPanel(
          context,
          title: 'Contact Info',
          children: [
            GlassTextField(
              hint: 'Phone (optional)',
              controller: _phoneController,
            ),
            const SizedBox(height: 10),
            GlassTextField(
              hint: 'Email (optional)',
              controller: _emailController,
            ),
            const SizedBox(height: 10),
            GlassTextField(
              hint: 'Chat handle (optional)',
              controller: _chatController,
            ),
          ],
        ),
      );
    }

    return widgets;
  }

  void _handlePreview() {
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final timing = _nonEmptyOrNull(_timingController.text);
    final previewTime = _isEventType
        ? (timing ?? 'Event time TBD')
        : _isAlertType
        ? (timing ?? 'Active now')
        : 'Active now';
    final requestBudget = _nonEmptyOrNull(_requestBudgetController.text);
    final previewPrice = _isSaleType
        ? _nonEmptyOrNull(_priceController.text)
        : _isRequestType && requestBudget != null
        ? 'Budget $requestBudget'
        : null;
    final detail = PostDetailData(
      title: title.isEmpty ? 'Untitled Post' : title,
      type: _selectedPostType,
      address: 'Address shared in post',
      description: description.isEmpty
          ? 'Add a description to see it here.'
          : description,
      price: previewPrice,
      rateAmount: _isGigType
          ? _nonEmptyOrNull(_rateAmountController.text)
          : null,
      rateDetail: _isGigType
          ? _nonEmptyOrNull(_rateDetailController.text)
          : null,
      phone: _showsContactFields
          ? _nonEmptyOrNull(_phoneController.text)
          : null,
      email: _showsContactFields
          ? _nonEmptyOrNull(_emailController.text)
          : null,
      chat: _showsContactFields ? _nonEmptyOrNull(_chatController.text) : null,
      time: previewTime,
      host: 'Posted by you',
      images: const [],
      authorName: 'Avery Lin',
      authorHandle: '@averylin',
      isPreview: true,
    );
    _openPostDetail(context, detail);
  }

  Future<void> _handlePublish() async {
    if (_isPublishing) return;
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    if (title.isEmpty || description.isEmpty) {
      _showStatus(context, 'Add a title and description before publishing');
      return;
    }
    setState(() {
      _isPublishing = true;
    });
    final timing = _nonEmptyOrNull(_timingController.text);
    final requestBudget = _nonEmptyOrNull(_requestBudgetController.text);
    final price = _isSaleType
        ? _nonEmptyOrNull(_priceController.text)
        : _isRequestType && requestBudget != null
        ? 'Budget $requestBudget'
        : null;
    try {
      await _circaApi.createPost(
        title: title,
        type: _selectedPostType,
        description: description,
        expiresInDays: _expiryDays,
        address: 'Address shared in post',
        displayTime: _isEventType
            ? (timing ?? 'Event time TBD')
            : _isAlertType
            ? (timing ?? 'Active now')
            : 'Active now',
        host: 'Posted by you',
        price: price,
        rateAmount: _isGigType
            ? _nonEmptyOrNull(_rateAmountController.text)
            : null,
        rateDetail: _isGigType
            ? _nonEmptyOrNull(_rateDetailController.text)
            : null,
        phone: _showsContactFields
            ? _nonEmptyOrNull(_phoneController.text)
            : null,
        email: _showsContactFields
            ? _nonEmptyOrNull(_emailController.text)
            : null,
        chat: _showsContactFields
            ? _nonEmptyOrNull(_chatController.text)
            : null,
      );
      if (!mounted) return;
      _resetDraft();
      _postRefreshTick.value++;
      _showStatus(context, 'Post set to expire in $_expiryDays days');
    } catch (_) {
      if (!mounted) return;
      _showStatus(context, 'Could not publish. Check the API server.');
    } finally {
      if (mounted) {
        setState(() {
          _isPublishing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = postTypeColor(_selectedPostType);
    final titleStyle = theme.textTheme.headlineMedium?.copyWith(
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
    );
    final typeSpecificFields = _buildTypeSpecificFields(context);
    return FadeTransition(
      opacity: _entryFade,
      child: SlideTransition(
        position: _entrySlide,
        child: ScaleTransition(
          scale: _entryScale,
          child: Column(
            children: [
              const SizedBox(height: kTitleBarTopInset),
              SizedBox(
                height: kTitleBarHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kScreenHorizontalPadding,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('New', style: titleStyle),
                            const SizedBox(width: 14),
                            _PostTypeDropdownChip(
                              label: _selectedPostType,
                              color: accent,
                              onTap: _handlePostTypeChange,
                            ),
                          ],
                        ),
                      ),
                      GlassIconButton(
                        icon: Symbols.close_rounded,
                        onTap: _handleCancel,
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: screenBodyPadding(context),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    GlassPanel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 16,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.image,
                              color: AppPalette.muted,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Add photo',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Square image works best',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppPalette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: AppPalette.muted,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    GlassTextField(
                      hint: 'Post Title',
                      controller: _titleController,
                    ),
                    const SizedBox(height: 14),
                    GlassTextField(
                      hint: 'Post Description',
                      maxLines: 4,
                      controller: _descriptionController,
                    ),
                    const SizedBox(height: 16),
                    ...typeSpecificFields,
                    if (typeSpecificFields.isNotEmpty)
                      const SizedBox(height: 16),
                    GlassPanel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 16,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.place,
                              color: AppPalette.muted,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Add location',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Choose a venue or drop a pin',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppPalette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            color: AppPalette.muted,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    GlassPanel(
                      padding: const EdgeInsets.all(14),
                      borderRadius: BorderRadius.circular(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Post expiry',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              _buildExpiryUpgradeButton(),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Posts expire in 1 week by default. Upgrade for custom expiry up to 1 month.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppPalette.muted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _buildExpiryStepperButton(
                                icon: Icons.remove,
                                enabled: _canChangeExpiry && _expiryDays > 1,
                                onTap: _decrementExpiryDays,
                              ),
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      '$_expiryDays days',
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '1 week',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(color: AppPalette.muted),
                                    ),
                                  ],
                                ),
                              ),
                              _buildExpiryStepperButton(
                                icon: Icons.add,
                                enabled: _canChangeExpiry && _expiryDays < 30,
                                onTap: _incrementExpiryDays,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    GradientButton(
                      label: 'Preview',
                      onTap: _handlePreview,
                      icon: Icons.visibility_rounded,
                      backgroundColor: AppPalette.panelStrong,
                      textColor: Colors.white,
                      borderColor: AppPalette.muted.withValues(alpha: 0.45),
                    ),
                    const SizedBox(height: 12),
                    GradientButton(
                      label: _isPublishing ? 'Publishing...' : 'Publish Post',
                      onTap: _isPublishing
                          ? () {}
                          : () => unawaited(_handlePublish()),
                    ),
                    const SizedBox(height: 28),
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

class _PostTypeDropdownChip extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _PostTypeDropdownChip({
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.expand_more, size: 18, color: color),
          ],
        ),
      ),
    );
  }
}

Future<TemplateData?> showPostTypeSheet(
  BuildContext context, {
  String? selectedTitle,
  bool highlightSelection = false,
}) {
  return showModalBottomSheet<TemplateData>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => PostTypeSheet(
      selectedTitle: selectedTitle,
      highlightSelection: highlightSelection,
    ),
  );
}

class PostTypeSheet extends StatelessWidget {
  final String? selectedTitle;
  final bool highlightSelection;

  const PostTypeSheet({
    super.key,
    this.selectedTitle,
    required this.highlightSelection,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          decoration: const BoxDecoration(gradient: kDrawerGradient),
          padding: EdgeInsets.only(bottom: 12 + bottomPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Choose Post Type',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              GridView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1,
                ),
                itemCount: _templates.length,
                itemBuilder: (context, index) {
                  final template = _templates[index];
                  return GestureDetector(
                    onTap: () => Navigator.of(context).pop(template),
                    child: TemplateCard(
                      template: template,
                      isSelected:
                          highlightSelection && template.title == selectedTitle,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TemplateData {
  final String title;
  final String subtitle;
  final IconData icon;

  const TemplateData({
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

const _templates = [
  TemplateData(
    title: 'General',
    subtitle: 'Start fresh',
    icon: Symbols.post_rounded,
  ),
  TemplateData(
    title: 'Event',
    subtitle: 'Promote a gathering',
    icon: Symbols.event_rounded,
  ),
  TemplateData(
    title: 'Sale',
    subtitle: 'List an item',
    icon: Symbols.sell_rounded,
  ),
  TemplateData(
    title: 'Gig',
    subtitle: 'Post a job',
    icon: Symbols.handyman_rounded,
  ),
  TemplateData(
    title: 'Request',
    subtitle: 'Ask the community',
    icon: Symbols.front_hand_rounded,
  ),
  TemplateData(
    title: 'Alert',
    subtitle: 'Alert neighbors',
    icon: Symbols.warning_amber_rounded,
  ),
];

class TemplateCard extends StatelessWidget {
  final TemplateData template;
  final bool isSelected;

  const TemplateCard({
    super.key,
    required this.template,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = postTypeColor(template.title);
    final isGeneral = template.title.toLowerCase() == 'general';
    final selectionColor = isGeneral ? AppPalette.primary : accent;
    final gradient = postTypeTileGradient(template.title);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSelected ? selectionColor : Colors.white.withOpacity(0.1),
          width: isSelected ? 1.2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isSelected
                ? selectionColor.withOpacity(0.25)
                : Colors.black.withOpacity(0.2),
            blurRadius: isSelected ? 16 : 12,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: accent.withOpacity(isGeneral ? 0.12 : 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                template.icon,
                size: 22,
                color: isGeneral ? Colors.white : accent,
                fill: 1,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              template.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LikesScreen extends StatefulWidget {
  const LikesScreen({super.key});

  @override
  State<LikesScreen> createState() => _LikesScreenState();
}

class _LikesScreenState extends State<LikesScreen> {
  int _segment = 0;
  bool _showMasonry = true;
  List<String> _likeFilterTypes = const [];
  Map<String, bool> _postTypes = {};
  List<LikeData> _activeLikeItems = List.of(_activeLikes);
  List<LikeData> _expiredLikeItems = List.of(_expiredLikes);
  bool _isLoading = false;
  String? _apiError;

  @override
  void initState() {
    super.initState();
    _likeFilterTypes = _buildLikeFilterTypes();
    _postTypes = {for (final type in _likeFilterTypes) type: true};
    _postRefreshTick.addListener(_loadLikes);
    unawaited(_loadLikes());
  }

  @override
  void dispose() {
    _postRefreshTick.removeListener(_loadLikes);
    super.dispose();
  }

  Future<void> _loadLikes() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _apiError = null;
    });
    try {
      final profileId = _authController.isSignedIn
          ? (await _circaApi.fetchMe()).id
          : kCurrentProfileId;
      final active = await _circaApi.fetchProfileLikes(
        profileId,
        status: 'active',
      );
      final expired = await _circaApi.fetchProfileLikes(
        profileId,
        status: 'expired',
      );
      if (!mounted) return;
      setState(() {
        _activeLikeItems = active
            .map((like) => _likeFromPost(like.post, like.status))
            .toList();
        _expiredLikeItems = expired
            .map((like) => _likeFromPost(like.post, like.status))
            .toList();
        _likeFilterTypes = _buildLikeFilterTypes();
        for (final type in _likeFilterTypes) {
          _postTypes.putIfAbsent(type, () => true);
        }
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _activeLikeItems = List.of(_activeLikes);
        _expiredLikeItems = List.of(_expiredLikes);
        _likeFilterTypes = _buildLikeFilterTypes();
        _postTypes = {for (final type in _likeFilterTypes) type: true};
        _isLoading = false;
        _apiError = 'Using local sample likes';
      });
    }
  }

  List<String> _buildLikeFilterTypes() {
    final present = <String>{
      ..._activeLikeItems.map((like) => like.type),
      ..._expiredLikeItems.map((like) => like.type),
    };
    const preferred = <String>[
      'General',
      'Event',
      'Sale',
      'Gig',
      'Request',
      'Alert',
      'Business',
      'Announcement',
      'NSFW',
    ];
    final ordered = <String>[
      ...preferred.where((type) => present.contains(type)),
    ];
    final extras = present.where((type) => !preferred.contains(type)).toList()
      ..sort();
    ordered.addAll(extras);
    return ordered;
  }

  void _openLikesSettings() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => LikesSettingsSheet(
        filterTypes: _likeFilterTypes,
        postTypes: _postTypes,
        onApply: (postTypes) {
          setState(() {
            _postTypes = Map<String, bool>.from(postTypes);
          });
        },
      ),
    );
  }

  void _openLikesSearch() {
    final likes = <LikeData>[..._activeLikeItems, ..._expiredLikeItems];
    final resultMap = <String, LikeData>{};
    final results = <SearchResultData>[];
    for (var i = 0; i < likes.length; i++) {
      final like = likes[i];
      final id = 'likes-$i-${like.title.hashCode.abs()}';
      resultMap[id] = like;
      results.add(_searchResultFromLike(id: id, like: like, index: i));
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SearchSheet(
        sourceResults: results,
        hintText: 'Search liked posts, tags, places',
        startTypingText: 'Start typing to search likes...',
        emptyResultsText: 'No liked posts found.',
        onResultTap: (item) {
          final like = resultMap[item.id];
          if (like == null) return;
          _openLikePost(like);
        },
      ),
    );
  }

  void _openLikePost(LikeData like) {
    if (like.id.isNotEmpty) {
      unawaited(_openLikePostFromApi(like));
      return;
    }
    final isGig = like.type.toLowerCase() == 'gig';
    final detail = PostDetailData(
      title: like.title,
      type: like.type,
      address: 'Address shared in post',
      location: like.location,
      description:
          'Liked post details appear here. Open the full post for updates.',
      rateAmount: isGig ? '\$18' : null,
      rateDetail: isGig ? 'per hour' : null,
      time: like.status,
      host: 'Liked by you',
      images: [like.imageUrl],
      authorName: 'Avery Lin',
      authorHandle: '@averylin',
    );
    _openPostDetail(context, detail);
  }

  Future<void> _openLikePostFromApi(LikeData like) async {
    try {
      final post = await _circaApi.fetchPost(like.id);
      if (!mounted) return;
      _openPostDetail(context, _detailFromPost(post));
    } catch (_) {
      final fallback = LikeData(
        title: like.title,
        type: like.type,
        status: like.status,
        imageUrl: like.imageUrl,
        location: like.location,
      );
      _openLikePost(fallback);
    }
  }

  @override
  Widget build(BuildContext context) {
    final likes = _segment == 0 ? _activeLikeItems : _expiredLikeItems;
    final typeFilteredLikes = likes
        .where((like) => _postTypes[like.type] ?? true)
        .toList();
    final filteredLikes = typeFilteredLikes;
    final headerPadding = screenBodyPadding(context, bottom: 0);
    final listPadding = screenBodyPadding(context, top: 0);
    final headerHeight =
        headerPadding.top + _segmentedHeaderRowHeight(context, fontSize: 14);

    return ScreenScaffold(
      title: 'Likes',
      actions: [
        GlassIconButton(icon: Symbols.search_rounded, onTap: _openLikesSearch),
        GlassIconButton(
          icon: Symbols.settings_rounded,
          onTap: _openLikesSettings,
        ),
      ],
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPersistentHeader(
            pinned: true,
            delegate: _PinnedHeaderDelegate(
              height: headerHeight,
              backgroundColor: AppPalette.background.withOpacity(0.95),
              child: Padding(
                padding: headerPadding,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: _segmentedHeaderRowHeight(context, fontSize: 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: SegmentedControl(
                              labels: const ['Active', 'Expired'],
                              selectedIndex: _segment,
                              fontSize: 14,
                              onChanged: (index) {
                                setState(() {
                                  _segment = index;
                                });
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          GlassIconButton(
                            icon: _showMasonry
                                ? Symbols.view_list_rounded
                                : Symbols.dashboard_rounded,
                            onTap: () {
                              setState(() {
                                _showMasonry = !_showMasonry;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: listPadding,
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 16),
                if (_isLoading || _apiError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GlassPanel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      child: Text(
                        _isLoading ? 'Loading likes...' : _apiError!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppPalette.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                if (_showMasonry)
                  LikeMasonryGrid(items: filteredLikes, onTap: _openLikePost)
                else
                  ...List.generate(filteredLikes.length, (index) {
                    final like = filteredLikes[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: DelayedReveal(
                        key: ValueKey('like-${like.title}-${like.imageUrl}'),
                        delay: Duration(milliseconds: 70 * index),
                        child: GestureDetector(
                          onTap: () => _openLikePost(like),
                          child: LikeTile(like: like),
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 24),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class LikesSettingsSheet extends StatefulWidget {
  final List<String> filterTypes;
  final Map<String, bool> postTypes;
  final void Function(Map<String, bool> postTypes) onApply;

  const LikesSettingsSheet({
    super.key,
    required this.filterTypes,
    required this.postTypes,
    required this.onApply,
  });

  @override
  State<LikesSettingsSheet> createState() => _LikesSettingsSheetState();
}

class _LikesSettingsSheetState extends State<LikesSettingsSheet> {
  late Map<String, bool> _postTypes;

  @override
  void initState() {
    super.initState();
    _postTypes = Map<String, bool>.from(widget.postTypes);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filterTypes = widget.filterTypes;
    final dividerColor = Colors.white.withOpacity(0.12);
    final switchBorderColor = dividerColor;
    final switchOutlineColor = MaterialStateProperty.resolveWith<Color?>((
      states,
    ) {
      if (states.contains(MaterialState.selected)) {
        return AppPalette.primary.withOpacity(0.6);
      }
      return switchBorderColor;
    });
    return DraggableScrollableSheet(
      initialChildSize: 0.52,
      minChildSize: 0.35,
      maxChildSize: 0.85,
      builder: (context, scrollController) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: const BoxDecoration(gradient: kDrawerGradient),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        Text(
                          'Likes Filters',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        ElevatedButton(
                          onPressed: () {
                            widget.onApply(_postTypes);
                            Navigator.of(context).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            textStyle: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text('Apply'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                      children: [
                        GlassPanel(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 6,
                                  bottom: 10,
                                ),
                                child: Text(
                                  'Show Types',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (filterTypes.isEmpty)
                                Text(
                                  'No post types available.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: AppPalette.muted,
                                  ),
                                )
                              else
                                ...filterTypes.map((type) {
                                  final isEnabled = _postTypes[type] ?? true;
                                  final accent = postTypeColor(type);
                                  return Column(
                                    children: [
                                      SwitchListTile(
                                        value: isEnabled,
                                        onChanged: (value) {
                                          setState(() {
                                            _postTypes[type] = value;
                                          });
                                        },
                                        contentPadding: EdgeInsets.zero,
                                        title: Row(
                                          children: [
                                            Icon(
                                              postTypeIcon(type),
                                              size: 18,
                                              color: accent,
                                              fill: 1,
                                            ),
                                            const SizedBox(width: 10),
                                            Text(formatPostTypeLabel(type)),
                                          ],
                                        ),
                                        activeColor: AppPalette.primary,
                                        activeTrackColor: AppPalette.primary
                                            .withOpacity(0.3),
                                        inactiveThumbColor: switchBorderColor,
                                        inactiveTrackColor: Colors.white
                                            .withOpacity(0.04),
                                        trackOutlineColor: switchOutlineColor,
                                      ),
                                      if (type != filterTypes.last)
                                        Divider(height: 1, color: dividerColor),
                                    ],
                                  );
                                }),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class LikeData {
  final String id;
  final String title;
  final String type;
  final String status;
  final String imageUrl;
  final String? location;

  const LikeData({
    this.id = '',
    required this.title,
    required this.type,
    required this.status,
    required this.imageUrl,
    this.location,
  });
}

SearchResultData _searchResultFromLike({
  required String id,
  required LikeData like,
  required int index,
}) {
  final gradient = postTypeTileGradient(like.type);
  return SearchResultData(
    id: id,
    title: like.title,
    tag: like.type,
    height: _likeMasonryHeights[index % _likeMasonryHeights.length],
    gradient: gradient.colors,
    imageUrl: like.imageUrl,
  );
}

const _activeLikes = [
  LikeData(
    title: 'Need Moving Boxes',
    type: 'Request',
    status: 'Liked',
    imageUrl: MockImages.boxes,
    location: 'North Loop',
  ),
  LikeData(
    title: 'Community Note',
    type: 'General',
    status: 'Liked',
    imageUrl: MockImages.cleanup,
    location: 'West River Park',
  ),
  LikeData(
    title: 'Neighborhood Potluck',
    type: 'Event',
    status: 'Liked',
    imageUrl: MockImages.potluck,
    location: 'Riverfront Warehouse Hall',
  ),
  LikeData(
    title: 'Weekend Dog Walker',
    type: 'Gig',
    status: 'Liked',
    imageUrl: MockImages.dog,
    location: 'North Loop',
  ),
  LikeData(
    title: 'Need a Ladder',
    type: 'Request',
    status: 'Liked',
    imageUrl: MockImages.boxes,
    location: 'Mill City',
  ),
  LikeData(
    title: 'Guitar Lessons \$25/hr',
    type: 'Gig',
    status: 'Liked · Feb 2 · 5:30 PM',
    imageUrl: MockImages.guitar,
    location: 'Downtown Studio',
  ),
  LikeData(
    title: 'Art Walk Tickets \$15',
    type: 'Event',
    status: 'Liked · Feb 3 · 7:00 PM',
    imageUrl: MockImages.art,
    location: 'Mill City Arts',
  ),
  LikeData(
    title: 'Fresh Bread Preorder \$6',
    type: 'Business',
    status: 'Liked · Feb 4 · 8:00 AM',
    imageUrl: MockImages.market,
    location: 'Stone Arch Market',
  ),
  LikeData(
    title: 'Need Ladder Borrow \$0',
    type: 'Request',
    status: 'Liked · Feb 4 · 6:15 PM',
    imageUrl: MockImages.boxes,
    location: 'North Loop',
  ),
  LikeData(
    title: 'Studio Sublet \$350/mo',
    type: 'Sale',
    status: 'Liked · Feb 5 · 9:00 AM',
    imageUrl: MockImages.studio,
    location: 'Warehouse District',
  ),
  LikeData(
    title: 'Weekend Ride Share \$8',
    type: 'Request',
    status: 'Liked · Feb 5 · 2:45 PM',
    imageUrl: MockImages.bike,
    location: 'St. Anthony Main',
  ),
  LikeData(
    title: 'Pet Sitting \$40/night',
    type: 'Gig',
    status: 'Liked · Feb 6 · 10:00 AM',
    imageUrl: MockImages.dog,
    location: 'Gold Medal Park',
  ),
  LikeData(
    title: 'Community Garden Signups \$5',
    type: 'Announcement',
    status: 'Liked · Feb 6 · 6:00 PM',
    imageUrl: MockImages.cleanup,
    location: 'West River Park',
  ),
  LikeData(
    title: 'Vintage Camera \$120',
    type: 'Sale',
    status: 'Liked · Feb 7 · 12:30 PM',
    imageUrl: MockImages.art,
    location: 'Nicollet Mall',
  ),
  LikeData(
    title: 'Open Mic Cover \$7',
    type: 'Event',
    status: 'Liked · Feb 7 · 8:30 PM',
    imageUrl: MockImages.openMic,
    location: 'Barley & Grain',
  ),
];

const _expiredLikes = [
  LikeData(
    title: 'Vintage Bike',
    type: 'Sale',
    status: 'Expired',
    imageUrl: MockImages.bike,
    location: 'North Loop Vintage Garage',
  ),
  LikeData(
    title: 'Community Cleanup',
    type: 'Event',
    status: 'Expired',
    imageUrl: MockImages.cleanup,
    location: 'West River Park',
  ),
  LikeData(
    title: 'Coffee Crawl \$12',
    type: 'Event',
    status: 'Expired · Jan 20 · 10:00 AM',
    imageUrl: MockImages.coffeeShop,
    location: 'Mill City',
  ),
  LikeData(
    title: 'Snowblower Rental \$25',
    type: 'Sale',
    status: 'Expired · Jan 18 · 8:00 AM',
    imageUrl: MockImages.boxes,
    location: 'Loring Park',
  ),
  LikeData(
    title: 'Yard Cleanup \$30',
    type: 'Gig',
    status: 'Expired · Jan 17 · 4:30 PM',
    imageUrl: MockImages.cleanup,
    location: 'Cedar Riverside',
  ),
  LikeData(
    title: 'Lost Wallet Alert \$20 Reward',
    type: 'Alert',
    status: 'Expired · Jan 16 · 7:45 PM',
    imageUrl: MockImages.market,
    location: 'North Loop',
  ),
  LikeData(
    title: 'Bike Tune-Up \$40',
    type: 'Gig',
    status: 'Expired · Jan 15 · 2:00 PM',
    imageUrl: MockImages.bike,
    location: 'Riverfront Bike Co.',
  ),
  LikeData(
    title: 'Neighborhood Swap \$0',
    type: 'General',
    status: 'Expired · Jan 14 · 11:00 AM',
    imageUrl: MockImages.market,
    location: 'Boom Island Park',
  ),
  LikeData(
    title: 'Pottery Class \$18',
    type: 'Event',
    status: 'Expired · Jan 13 · 6:30 PM',
    imageUrl: MockImages.studio,
    location: 'Northeast Arts Center',
  ),
  LikeData(
    title: 'Dog Adoption Fair \$5',
    type: 'Event',
    status: 'Expired · Jan 12 · 1:00 PM',
    imageUrl: MockImages.dog,
    location: 'Minneapolis Animal Shelter',
  ),
  LikeData(
    title: 'Pop-up Vendor Booth \$60',
    type: 'Business',
    status: 'Expired · Jan 11 · 9:00 AM',
    imageUrl: MockImages.market,
    location: 'Mill City Hall',
  ),
  LikeData(
    title: 'Parking Spot Rental \$75',
    type: 'Sale',
    status: 'Expired · Jan 10 · 5:00 PM',
    imageUrl: MockImages.boxes,
    location: 'North Loop',
  ),
];

const _likeMasonryHeights = [150.0, 190.0, 220.0];

class LikeTile extends StatelessWidget {
  final LikeData like;

  const LikeTile({super.key, required this.like});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      borderRadius: BorderRadius.circular(18),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                like.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    const Icon(Icons.favorite, color: AppPalette.muted),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  like.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${like.type} · ${like.status}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppPalette.muted,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppPalette.muted),
        ],
      ),
    );
  }
}

class LikeMasonryGrid extends StatelessWidget {
  final List<LikeData> items;
  final ValueChanged<LikeData> onTap;

  const LikeMasonryGrid({super.key, required this.items, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final left = <_LikeMasonryEntry>[];
    final right = <_LikeMasonryEntry>[];
    for (var i = 0; i < items.length; i++) {
      final entry = _LikeMasonryEntry(
        like: items[i],
        imageHeight: _likeMasonryHeights[i % _likeMasonryHeights.length],
        index: i,
      );
      if (i.isEven) {
        left.add(entry);
      } else {
        right.add(entry);
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            children: left
                .map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DelayedReveal(
                      delay: Duration(milliseconds: 60 * entry.index),
                      child: LikeMasonryCard(
                        like: entry.like,
                        imageHeight: entry.imageHeight,
                        onTap: () => onTap(entry.like),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            children: right
                .map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DelayedReveal(
                      delay: Duration(milliseconds: 60 * entry.index),
                      child: LikeMasonryCard(
                        like: entry.like,
                        imageHeight: entry.imageHeight,
                        onTap: () => onTap(entry.like),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }
}

class _LikeMasonryEntry {
  final LikeData like;
  final double imageHeight;
  final int index;

  const _LikeMasonryEntry({
    required this.like,
    required this.imageHeight,
    required this.index,
  });
}

class LikeMasonryCard extends StatelessWidget {
  final LikeData like;
  final double imageHeight;
  final VoidCallback onTap;

  const LikeMasonryCard({
    super.key,
    required this.like,
    required this.imageHeight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: GlassPanel(
        padding: EdgeInsets.zero,
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              child: SizedBox(
                width: double.infinity,
                height: imageHeight,
                child: Image.network(
                  like.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: Colors.white.withOpacity(0.08),
                    child: const Center(
                      child: Icon(Icons.favorite, color: AppPalette.muted),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    like.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${like.type} · ${like.status}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppPalette.muted,
                    ),
                  ),
                  if (like.location != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      like.location!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppPalette.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _segment = 0;
  bool _showProfileMasonry = true;
  CircaProfile? _profile;
  List<LikeData> _activeProfilePosts = List.of(_profilePostsActive);
  List<LikeData> _pastProfilePosts = List.of(_profilePostsPast);
  bool _isLoading = false;
  String? _apiError;

  @override
  void initState() {
    super.initState();
    _postRefreshTick.addListener(_loadProfileData);
    unawaited(_loadProfileData());
  }

  @override
  void dispose() {
    _postRefreshTick.removeListener(_loadProfileData);
    super.dispose();
  }

  Future<void> _loadProfileData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _apiError = null;
    });
    try {
      final profile = _authController.isSignedIn
          ? await _circaApi.fetchMe()
          : await _circaApi.fetchProfile(kCurrentProfileId);
      final active = await _circaApi.fetchProfilePosts(
        profile.id,
        status: 'active',
      );
      final past = await _circaApi.fetchProfilePosts(
        profile.id,
        status: 'past',
      );
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _activeProfilePosts = active
            .map((post) => _likeFromPost(post, post.displayTime))
            .toList();
        _pastProfilePosts = past
            .map((post) => _likeFromPost(post, post.displayTime))
            .toList();
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _activeProfilePosts = List.of(_profilePostsActive);
        _pastProfilePosts = List.of(_profilePostsPast);
        _isLoading = false;
        _apiError = 'Using local sample profile';
      });
    }
  }

  void _openProfileSettings() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const ProfileSettingsScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(1, 0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          );
        },
      ),
    );
  }

  void _openProfileSearch() {
    final posts = <LikeData>[..._activeProfilePosts, ..._pastProfilePosts];
    final resultMap = <String, LikeData>{};
    final results = <SearchResultData>[];
    for (var i = 0; i < posts.length; i++) {
      final post = posts[i];
      final id = 'profile-$i-${post.title.hashCode.abs()}';
      resultMap[id] = post;
      results.add(_searchResultFromLike(id: id, like: post, index: i));
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SearchSheet(
        sourceResults: results,
        hintText: 'Search my posts, tags, places',
        startTypingText: 'Start typing to search your posts...',
        emptyResultsText: 'No matching posts found.',
        onResultTap: (item) {
          final post = resultMap[item.id];
          if (post == null) return;
          _openProfilePost(post);
        },
      ),
    );
  }

  void _openProfilePost(LikeData post) {
    if (post.id.isNotEmpty) {
      unawaited(_openProfilePostFromApi(post));
      return;
    }
    final detail = PostDetailData(
      title: post.title,
      type: post.type,
      address: 'Address shared in post',
      location: post.location,
      description: 'Post details appear here. Open the full post for updates.',
      time: post.status,
      host: 'Posted by you',
      images: [post.imageUrl],
      authorName: 'Avery Lin',
      authorHandle: '@averylin',
      isOwner: true,
    );
    _openPostDetail(context, detail);
  }

  Future<void> _openProfilePostFromApi(LikeData item) async {
    try {
      final post = await _circaApi.fetchPost(item.id);
      if (!mounted) return;
      _openPostDetail(context, _detailFromPost(post, isOwner: true));
    } catch (_) {
      final fallback = LikeData(
        title: item.title,
        type: item.type,
        status: item.status,
        imageUrl: item.imageUrl,
        location: item.location,
      );
      _openProfilePost(fallback);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final posts = _segment == 0 ? _activeProfilePosts : _pastProfilePosts;
    final filteredPosts = posts;
    final profile = _profile;
    final segmentTopGap = 8.0;
    final headerHeight =
        _segmentedHeaderRowHeight(context, fontSize: 14) + segmentTopGap;
    return ScreenScaffold(
      title: 'Profile',
      actions: [
        GlassIconButton(
          icon: Symbols.search_rounded,
          onTap: _openProfileSearch,
        ),
        GlassIconButton(
          icon: Symbols.settings_rounded,
          onTap: _openProfileSettings,
        ),
      ],
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: screenBodyPadding(context, bottom: 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                children: [
                  GlassPanel(
                    padding: const EdgeInsets.all(16),
                    borderRadius: BorderRadius.circular(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.12),
                                  width: 1,
                                ),
                              ),
                              child: ClipOval(
                                child: Image.network(
                                  profile?.avatarUrl ?? MockImages.profile,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Icon(
                                        Icons.person,
                                        color: AppPalette.background,
                                      ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    profile?.displayName ?? 'Avery Lin',
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '@${profile?.handle ?? 'averylin'}',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: AppPalette.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            StatPill(
                              label:
                                  '${profile?.postCount ?? _activeProfilePosts.length} Posts',
                              color: AppPalette.primary,
                              icon: Symbols.post_rounded,
                            ),
                            StatPill(
                              label:
                                  '${profile?.likeCount ?? _activeLikes.length} Likes',
                              color: AppPalette.rose,
                              icon: Symbols.favorite_rounded,
                            ),
                            StatPill(
                              label: profile?.joinedLabel ?? 'Jan 2026',
                              color: AppPalette.blue,
                              icon: Symbols.person_add_alt_rounded,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _PinnedHeaderDelegate(
              height: headerHeight,
              backgroundColor: AppPalette.background.withOpacity(0.95),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kScreenHorizontalPadding,
                ),
                child: SizedBox(
                  height: headerHeight,
                  child: Column(
                    children: [
                      SizedBox(height: segmentTopGap),
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                              child: SegmentedControl(
                                labels: const ['Active', 'Past'],
                                selectedIndex: _segment,
                                fontSize: 14,
                                onChanged: (index) {
                                  setState(() {
                                    _segment = index;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            GlassIconButton(
                              icon: _showProfileMasonry
                                  ? Symbols.view_list_rounded
                                  : Symbols.dashboard_rounded,
                              onTap: () {
                                setState(() {
                                  _showProfileMasonry = !_showProfileMasonry;
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: screenBodyPadding(context, top: 0),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 16),
                if (_isLoading || _apiError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GlassPanel(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      child: Text(
                        _isLoading ? 'Loading profile...' : _apiError!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppPalette.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                if (_showProfileMasonry)
                  LikeMasonryGrid(items: filteredPosts, onTap: _openProfilePost)
                else
                  ...List.generate(filteredPosts.length, (index) {
                    final post = filteredPosts[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: DelayedReveal(
                        delay: Duration(milliseconds: 70 * index),
                        child: GestureDetector(
                          onTap: () => _openProfilePost(post),
                          child: LikeTile(like: post),
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 28),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileSettingsScreen extends StatelessWidget {
  const ProfileSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: AppPalette.background,
      body: Stack(
        children: [
          const AmbientBackground(),
          const BottomScrim(),
          SafeArea(
            bottom: false,
            child: ScreenScaffold(
              title: 'Settings',
              actions: [
                GlassIconButton(
                  icon: Symbols.close_rounded,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
              body: ListView(
                padding: screenBodyPadding(context, top: 12, bottom: 24),
                physics: const BouncingScrollPhysics(),
                children: [
                  ...List.generate(_settingsItems.length, (index) {
                    final item = _settingsItems[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassPanel(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        borderRadius: BorderRadius.circular(18),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(item.icon, color: AppPalette.muted),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.subtitle,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppPalette.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              color: AppPalette.muted,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  if (_authController.isConfigured &&
                      _authController.isSignedIn) ...[
                    const SizedBox(height: 6),
                    GradientButton(
                      label: 'Sign Out',
                      icon: Symbols.logout_rounded,
                      backgroundColor: AppPalette.panelStrong,
                      textColor: Colors.white,
                      borderColor: AppPalette.muted.withValues(alpha: 0.45),
                      onTap: () {
                        _authController.signOut();
                        Navigator.of(context).pop();
                      },
                    ),
                  ],
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _profilePostsActive = [
  LikeData(
    title: 'Need Moving Boxes',
    type: 'Request',
    status: 'Oct 4',
    imageUrl: MockImages.boxes,
    location: 'North Loop',
  ),
  LikeData(
    title: 'Community Note',
    type: 'General',
    status: 'Oct 5',
    imageUrl: MockImages.cleanup,
    location: 'West River Park',
  ),
  LikeData(
    title: 'Sunset Yoga Class \$12',
    type: 'Event',
    status: 'Feb 2 · 6:30 PM',
    imageUrl: MockImages.yoga,
    location: 'Riverfront Lawn',
  ),
  LikeData(
    title: 'Guitar Lessons \$25/hr',
    type: 'Gig',
    status: 'Feb 3 · 5:00 PM',
    imageUrl: MockImages.guitar,
    location: 'Downtown Studio',
  ),
  LikeData(
    title: 'Pop-up Art Market \$8 entry',
    type: 'Event',
    status: 'Feb 5 · 11:00 AM',
    imageUrl: MockImages.market,
    location: 'Mill City Hall',
  ),
  LikeData(
    title: 'Vintage Desk Lamp \$30',
    type: 'Sale',
    status: 'Feb 6 · 1:00 PM',
    imageUrl: MockImages.art,
    location: 'Warehouse District',
  ),
  LikeData(
    title: 'Need Snow Shovel Help \$15',
    type: 'Request',
    status: 'Feb 6 · 8:00 AM',
    imageUrl: MockImages.boxes,
    location: 'North Loop',
  ),
  LikeData(
    title: 'Lost Dog Alert \$100 Reward',
    type: 'Alert',
    status: 'Feb 1 · 9:10 PM',
    imageUrl: MockImages.dog,
    location: 'Gold Medal Park',
  ),
  LikeData(
    title: 'Curbside Coffee Pop-up \$4',
    type: 'Business',
    status: 'Feb 7 · 7:00 AM',
    imageUrl: MockImages.coffeeShop,
    location: 'Stone Arch Plaza',
  ),
  LikeData(
    title: 'Community Cleanup Brunch \$5',
    type: 'Announcement',
    status: 'Feb 7 · 9:30 AM',
    imageUrl: MockImages.cleanup,
    location: 'West River Park',
  ),
  LikeData(
    title: 'Basement Storage Boxes \$20',
    type: 'Sale',
    status: 'Feb 8 · 2:30 PM',
    imageUrl: MockImages.boxes,
    location: 'Cedar Riverside',
  ),
  LikeData(
    title: 'Open Mic Host Needed \$60',
    type: 'Gig',
    status: 'Feb 9 · 8:00 PM',
    imageUrl: MockImages.openMic,
    location: 'Barley & Grain',
  ),
];

const _profilePostsPast = [
  LikeData(
    title: 'Open Mic Night',
    type: 'Event',
    status: 'Sep 21',
    imageUrl: MockImages.openMic,
    location: 'Barley & Grain',
  ),
  LikeData(
    title: 'Lost Cat Near 4th Ave',
    type: 'Alert',
    status: 'Sep 18',
    imageUrl: MockImages.cat,
    location: 'Gold Medal Park',
  ),
  LikeData(
    title: 'Neighborhood Potluck \$10 plate',
    type: 'Event',
    status: 'Jan 20 · 6:00 PM',
    imageUrl: MockImages.potluck,
    location: 'Riverfront Warehouse Hall',
  ),
  LikeData(
    title: 'Weekend Dog Walker \$45',
    type: 'Gig',
    status: 'Jan 18 · 9:00 AM',
    imageUrl: MockImages.dog,
    location: 'North Loop',
  ),
  LikeData(
    title: 'Used Road Bike \$220',
    type: 'Sale',
    status: 'Jan 16 · 3:00 PM',
    imageUrl: MockImages.bike,
    location: 'North Loop Vintage Garage',
  ),
  LikeData(
    title: 'Furniture Moving Help \$35',
    type: 'Request',
    status: 'Jan 15 · 4:30 PM',
    imageUrl: MockImages.boxes,
    location: 'Mill City',
  ),
  LikeData(
    title: 'Community Note: Street Closure \$0',
    type: 'General',
    status: 'Jan 14 · 7:15 AM',
    imageUrl: MockImages.market,
    location: 'Nicollet Mall',
  ),
  LikeData(
    title: 'Cat Found Near 5th Ave \$50 reward',
    type: 'Alert',
    status: 'Jan 12 · 9:00 PM',
    imageUrl: MockImages.cat,
    location: 'Gold Medal Park',
  ),
  LikeData(
    title: 'Art Studio Tour \$12',
    type: 'Event',
    status: 'Jan 10 · 2:00 PM',
    imageUrl: MockImages.studio,
    location: 'Northeast Arts Center',
  ),
  LikeData(
    title: 'Coffee Pop-up Shift \$80',
    type: 'Gig',
    status: 'Jan 9 · 6:00 AM',
    imageUrl: MockImages.barista,
    location: 'Downtown',
  ),
  LikeData(
    title: 'Garage Sale Bundle \$50',
    type: 'Sale',
    status: 'Jan 8 · 10:00 AM',
    imageUrl: MockImages.boxes,
    location: 'Boom Island Park',
  ),
  LikeData(
    title: 'Community Cleanup Crew \$20 lunch',
    type: 'Announcement',
    status: 'Jan 7 · 8:00 AM',
    imageUrl: MockImages.cleanup,
    location: 'West River Park',
  ),
];

class SettingItem {
  final String title;
  final String subtitle;
  final IconData icon;

  const SettingItem({
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

const _settingsItems = [
  SettingItem(
    title: 'Edit Profile',
    subtitle: 'Update photo and profile details',
    icon: Icons.edit,
  ),
  SettingItem(
    title: 'Location privacy',
    subtitle: 'Control who sees your home board',
    icon: Icons.gps_fixed,
  ),
  SettingItem(
    title: 'Notifications',
    subtitle: 'Mentions, replies, and nearby posts',
    icon: Icons.notifications_none,
  ),
  SettingItem(
    title: 'Account security',
    subtitle: 'Change password, sessions',
    icon: Icons.lock_outline,
  ),
  SettingItem(
    title: 'Help and feedback',
    subtitle: 'FAQs and contact support',
    icon: Icons.help_outline,
  ),
];

class StatPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color, fill: 1),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class GlassTextField extends StatelessWidget {
  final String hint;
  final int maxLines;
  final TextEditingController? controller;

  const GlassTextField({
    super.key,
    required this.hint,
    this.maxLines = 1,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderRadius: BorderRadius.circular(18),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration.collapsed(
          hintText: hint,
          hintStyle: const TextStyle(color: AppPalette.muted),
        ),
      ),
    );
  }
}

class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final Color backgroundColor;
  final Color textColor;
  final Color? borderColor;
  final double borderWidth;

  const GradientButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.backgroundColor = AppPalette.primary,
    this.textColor = AppPalette.background,
    this.borderColor,
    this.borderWidth = 1,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: backgroundColor,
          border: borderColor == null
              ? null
              : Border.all(color: borderColor!, width: borderWidth),
          boxShadow: [
            BoxShadow(
              color: backgroundColor.withOpacity(0.4),
              blurRadius: 16,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: textColor),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SegmentedControl extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final double fontSize;

  const SegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.fontSize = 12,
  });

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      padding: const EdgeInsets.all(6),
      borderRadius: BorderRadius.circular(18),
      child: Row(
        children: List.generate(labels.length, (index) {
          final isSelected = index == selectedIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? Colors.white.withOpacity(0.2)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(
                    labels[index],
                    style: TextStyle(
                      color: isSelected ? Colors.white : AppPalette.muted,
                      fontWeight: FontWeight.w600,
                      fontSize: fontSize,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _PinnedHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;
  final Color? backgroundColor;

  _PinnedHeaderDelegate({
    required this.height,
    required this.child,
    this.backgroundColor,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(color: backgroundColor, child: child);
  }

  @override
  bool shouldRebuild(covariant _PinnedHeaderDelegate oldDelegate) {
    return height != oldDelegate.height ||
        backgroundColor != oldDelegate.backgroundColor ||
        child != oldDelegate.child;
  }
}

class DelayedReveal extends StatefulWidget {
  final Widget child;
  final Duration delay;

  const DelayedReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });

  @override
  State<DelayedReveal> createState() => _DelayedRevealState();
}

class _DelayedRevealState extends State<DelayedReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    Future.delayed(widget.delay, () {
      if (mounted) {
        _controller.forward();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

OverlayEntry? _toastEntry;
Timer? _toastTimer;
GlobalKey<_TopToastState>? _toastKey;

void _showStatus(BuildContext context, String message) {
  _toastTimer?.cancel();
  _toastEntry?.remove();
  _toastEntry = null;
  _toastKey = null;

  final overlay = Overlay.of(context, rootOverlay: true);
  if (overlay == null) {
    return;
  }

  final key = GlobalKey<_TopToastState>();
  _toastKey = key;
  _toastEntry = OverlayEntry(
    builder: (context) =>
        _TopToast(key: key, message: message, onDismissed: _clearToast),
  );
  overlay.insert(_toastEntry!);
  _toastTimer = Timer(const Duration(milliseconds: 1600), () {
    _toastKey?.currentState?.dismiss();
  });
}

void _clearToast() {
  _toastTimer?.cancel();
  _toastTimer = null;
  _toastEntry?.remove();
  _toastEntry = null;
  _toastKey = null;
}

class _TopToast extends StatefulWidget {
  final String message;
  final VoidCallback onDismissed;

  const _TopToast({
    super.key,
    required this.message,
    required this.onDismissed,
  });

  @override
  State<_TopToast> createState() => _TopToastState();
}

class _TopToastState extends State<_TopToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.25),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void dismiss() {
    if (_isDismissing) return;
    _isDismissing = true;
    _controller.reverse().then((_) {
      if (mounted) {
        widget.onDismissed();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
          child: SlideTransition(
            position: _slide,
            child: FadeTransition(
              opacity: _fade,
              child: Dismissible(
                key: const ValueKey('top-toast'),
                direction: DismissDirection.up,
                onDismissed: (_) => widget.onDismissed(),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: GlassPanel(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 18,
                          color: AppPalette.mint,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            widget.message,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _formatTime(DateTime time) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  final period = time.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$minute $period';
}

String _handleFromName(String name) {
  final slug = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '');
  return slug.isEmpty ? 'circa' : slug;
}
