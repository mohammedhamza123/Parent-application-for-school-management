import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/push_notification_service.dart';
import '../../domain/models/parent_models.dart';
import '../bloc/parent_bloc.dart';

enum _ParentDashboardTab { overview, transactions, notifications }

class ParentHomePage extends StatefulWidget {
  const ParentHomePage({super.key});

  @override
  State<ParentHomePage> createState() => _ParentHomePageState();
}

class _ParentHomePageState extends State<ParentHomePage> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  _ParentDashboardTab _selectedTab = _ParentDashboardTab.overview;
  StreamSubscription<String>? _tokenRefreshSubscription;

  @override
  void initState() {
    super.initState();
    if (PushNotificationService.instance.isSupportedPlatform) {
      final bloc = context.read<ParentBloc>();
      _tokenRefreshSubscription = PushNotificationService
          .instance
          .onTokenRefresh
          .listen((token) {
            final authToken = bloc.state.token;
            if (authToken == null || token.trim().isEmpty) return;
            bloc.add(ParentDeviceTokenSyncRequested(token));
          });
    }
  }

  @override
  void dispose() {
    _tokenRefreshSubscription?.cancel();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: BlocConsumer<ParentBloc, ParentState>(
        listenWhen: (previous, current) =>
            previous.error != current.error ||
            previous.message != current.message ||
            previous.token != current.token,
        listener: (context, state) {
          if (!mounted) return;
          final messenger = ScaffoldMessenger.of(context);
          if (state.error != null) {
            messenger
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(state.error!)));
          } else if (state.message != null) {
            messenger
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(state.message!)));
          }
          if (state.token == null) {
            _passwordController.clear();
            setState(() => _selectedTab = _ParentDashboardTab.overview);
          } else {
            _syncCurrentDeviceToken();
          }
        },
        builder: (context, state) {
          final overview = state.overview;
          final showDashboard = state.token != null && overview != null;
          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) async {
              if (didPop) return;
              final navigator = Navigator.of(context);
              final shouldPop = await _handleBack(state);
              if (!mounted || !shouldPop) return;
              navigator.pop();
            },
            child: Scaffold(
              body: Stack(
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFFF1F5FF),
                          Color(0xFFF8FAFC),
                          Color(0xFFFFFFFF),
                        ],
                      ),
                    ),
                    child: SafeArea(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: showDashboard
                            ? _ParentDashboardView(
                                overview: overview,
                                selectedTab: _selectedTab,
                                loading: state.loading,
                                onTabChanged: (tab) =>
                                    setState(() => _selectedTab = tab),
                                onRefresh: () => context.read<ParentBloc>().add(
                                  const ParentOverviewRequested(),
                                ),
                                onOpenSettings: () => _openSettingsSheet(state),
                                onEditDailyLimit: () =>
                                    _openDailyLimitDialog(overview),
                              )
                            : _ParentLoginView(
                                usernameController: _usernameController,
                                passwordController: _passwordController,
                                loading: state.loading,
                                onLogin: _handleLogin,
                              ),
                      ),
                    ),
                  ),
                  if (state.loading && showDashboard) const _LoadingOverlay(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _handleLogin() {
    FocusScope.of(context).unfocus();
    context.read<ParentBloc>().add(
      ParentLoginRequested(
        _usernameController.text.trim(),
        _passwordController.text.trim(),
      ),
    );
  }

  Future<bool> _handleBack(ParentState state) async {
    final showDashboard = state.token != null && state.overview != null;
    if (showDashboard) {
      if (_selectedTab != _ParentDashboardTab.overview) {
        setState(() => _selectedTab = _ParentDashboardTab.overview);
        return false;
      }
      final shouldExit = await _showConfirmDialog(
        title: 'الخروج من التطبيق',
        message: 'هل تريد إغلاق تطبيق ولي الأمر؟',
        confirmText: 'إغلاق',
      );
      return shouldExit ?? false;
    }
    final shouldExit = await _showConfirmDialog(
      title: 'إغلاق الشاشة',
      message: 'هل تريد الخروج من تطبيق ولي الأمر؟',
      confirmText: 'إغلاق',
    );
    return shouldExit ?? false;
  }

  Future<void> _openSettingsSheet(ParentState state) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'الإعدادات',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(height: 14),
                _SettingsTile(
                  icon: Icons.lock_reset_rounded,
                  title: 'تغيير كلمة المرور',
                  subtitle: 'تحديث كلمة مرور حساب ولي الأمر',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _openChangePasswordDialog();
                  },
                ),
                const SizedBox(height: 10),
                _SettingsTile(
                  icon: Icons.logout_rounded,
                  title: 'تسجيل الخروج',
                  subtitle: 'الخروج الآمن من التطبيق',
                  foreground: const Color(0xFFB42318),
                  onTap: () async {
                    final sheetNavigator = Navigator.of(sheetContext);
                    final confirmed = await _showConfirmDialog(
                      title: 'تسجيل الخروج',
                      message: 'هل تريد تسجيل الخروج من حساب ولي الأمر؟',
                      confirmText: 'تسجيل الخروج',
                    );
                    if (!mounted || confirmed != true) return;
                    sheetNavigator.pop();
                    context.read<ParentBloc>().add(
                      const ParentLogoutRequested(),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openChangePasswordDialog() async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('تغيير كلمة المرور'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'أدخل كلمة المرور الحالية ثم كلمة المرور الجديدة. يفضّل أن تكون قوية ومختلفة عن القديمة.',
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: currentController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'كلمة المرور الحالية',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'كلمة المرور الجديدة',
                    prefixIcon: Icon(Icons.lock_reset_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'تأكيد كلمة المرور الجديدة',
                    prefixIcon: Icon(Icons.verified_user_outlined),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () {
                final currentPassword = currentController.text.trim();
                final newPassword = newController.text.trim();
                final confirmPassword = confirmController.text.trim();
                if (currentPassword.isEmpty || newPassword.isEmpty) {
                  _showInlineMessage('يرجى تعبئة جميع الحقول');
                  return;
                }
                if (newPassword.length < 8) {
                  _showInlineMessage(
                    'كلمة المرور الجديدة يجب أن تكون 8 أحرف على الأقل',
                  );
                  return;
                }
                if (newPassword != confirmPassword) {
                  _showInlineMessage('تأكيد كلمة المرور غير مطابق');
                  return;
                }
                context.read<ParentBloc>().add(
                  ParentPasswordChangeRequested(
                    currentPassword: currentPassword,
                    newPassword: newPassword,
                  ),
                );
                Navigator.of(dialogContext).pop();
              },
              child: const Text('حفظ التغيير'),
            ),
          ],
        );
      },
    );
    currentController.dispose();
    newController.dispose();
    confirmController.dispose();
  }

  Future<void> _openDailyLimitDialog(ParentOverview overview) async {
    final controller = TextEditingController(
      text: overview.wallet.dailySpendingLimit?.toStringAsFixed(0) ?? '',
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('تحديد سقف السحب اليومي'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'يمكنك وضع سقف يومي لمصروف البطاقة. اترك الحقل فارغاً أو 0 لإلغاء السقف.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'السقف اليومي',
                  suffixText: 'د.ل',
                  prefixIcon: Icon(Icons.shield_outlined),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () {
                context.read<ParentBloc>().add(
                  const ParentDailyLimitSaved(null),
                );
                Navigator.of(dialogContext).pop();
              },
              child: const Text('إلغاء السقف'),
            ),
            ElevatedButton(
              onPressed: () {
                final raw = controller.text.trim();
                final parsed = raw.isEmpty ? null : double.tryParse(raw);
                if (raw.isNotEmpty && (parsed == null || parsed < 0)) {
                  _showInlineMessage('أدخل قيمة صحيحة للسقف اليومي');
                  return;
                }
                context.read<ParentBloc>().add(ParentDailyLimitSaved(parsed));
                Navigator.of(dialogContext).pop();
              },
              child: const Text('حفظ'),
            ),
          ],
        );
      },
    );
    controller.dispose();
  }

  Future<bool?> _showConfirmDialog({
    required String title,
    required String message,
    required String confirmText,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(confirmText),
            ),
          ],
        );
      },
    );
  }

  void _showInlineMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _syncCurrentDeviceToken() async {
    if (!PushNotificationService.instance.isSupportedPlatform) return;
    final deviceToken = await PushNotificationService.instance.getToken();
    if (!mounted || deviceToken == null || deviceToken.trim().isEmpty) return;
    context.read<ParentBloc>().add(ParentDeviceTokenSyncRequested(deviceToken));
  }
}

class _ParentLoginView extends StatelessWidget {
  const _ParentLoginView({
    required this.usernameController,
    required this.passwordController,
    required this.loading,
    required this.onLogin,
  });

  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final bool loading;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            elevation: 0,
            color: Colors.white.withValues(alpha: 0.97),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(32),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 210,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: const LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [Color(0xFF0F172A), Color(0xFF2563EB)],
                      ),
                    ),
                    padding: const EdgeInsets.all(24),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: Color(0x1FFFFFFF),
                          child: Icon(
                            Icons.family_restroom_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                        SizedBox(height: 18),
                        Text(
                          'بوابة ولي الأمر',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'تجربة متابعة مدرسية مصممة للموبايل: بطاقة الطالب، الرصيد، السقف اليومي، التنبيهات، والحركة الشرائية بشكل مرتب وواضح.',
                          style: TextStyle(
                            color: Color(0xFFDBEAFE),
                            fontSize: 14,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  TextField(
                    controller: usernameController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'اسم المستخدم',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    onSubmitted: (_) => onLogin(),
                    decoration: const InputDecoration(
                      labelText: 'كلمة المرور',
                      prefixIcon: Icon(Icons.lock_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 54,
                    child: ElevatedButton.icon(
                      onPressed: loading ? null : onLogin,
                      icon: loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.login_rounded),
                      label: Text(
                        loading ? 'جاري تسجيل الدخول...' : 'دخول ولي الأمر',
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'واجهة مهيأة للموبايل وقابلة للتسليم، مع تجربة واضحة وسريعة لولي الأمر.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 12.8),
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

class _ParentDashboardView extends StatelessWidget {
  const _ParentDashboardView({
    required this.overview,
    required this.selectedTab,
    required this.loading,
    required this.onTabChanged,
    required this.onRefresh,
    required this.onOpenSettings,
    required this.onEditDailyLimit,
  });

  final ParentOverview overview;
  final _ParentDashboardTab selectedTab;
  final bool loading;
  final ValueChanged<_ParentDashboardTab> onTabChanged;
  final VoidCallback onRefresh;
  final VoidCallback onOpenSettings;
  final VoidCallback onEditDailyLimit;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DashboardHero(
                    overview: overview,
                    loading: loading,
                    onRefresh: onRefresh,
                    onOpenSettings: onOpenSettings,
                  ),
                  const SizedBox(height: 14),
                  _DashboardTabs(
                    selectedTab: selectedTab,
                    onTabChanged: onTabChanged,
                  ),
                  const SizedBox(height: 14),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: switch (selectedTab) {
                      _ParentDashboardTab.overview => _OverviewTab(
                        overview: overview,
                        onEditDailyLimit: onEditDailyLimit,
                      ),
                      _ParentDashboardTab.transactions => _TransactionsTab(
                        overview: overview,
                      ),
                      _ParentDashboardTab.notifications => _NotificationsTab(
                        overview: overview,
                      ),
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardHero extends StatelessWidget {
  const _DashboardHero({
    required this.overview,
    required this.loading,
    required this.onRefresh,
    required this.onOpenSettings,
  });

  final ParentOverview overview;
  final bool loading;
  final VoidCallback onRefresh;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF0F172A), Color(0xFF1D4ED8), Color(0xFF38BDF8)],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x331D4ED8),
            blurRadius: 28,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مرحباً ولي أمر الطالب ${overview.student.fullName}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'أهلاً ${overview.parentName}، تم ترتيب كل شيء لك في تجربة أوضح وأهدأ: نظرة عامة، حركة البطاقة، الإشعارات، والإعدادات.',
                      style: const TextStyle(
                        color: Color(0xFFE0F2FE),
                        fontSize: 13.4,
                        height: 1.55,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  _CircleActionButton(
                    icon: loading
                        ? Icons.hourglass_top_rounded
                        : Icons.refresh_rounded,
                    onPressed: loading ? null : onRefresh,
                    background: Colors.white.withValues(alpha: 0.16),
                    foreground: Colors.white,
                  ),
                  const SizedBox(height: 10),
                  _CircleActionButton(
                    icon: Icons.settings_rounded,
                    onPressed: onOpenSettings,
                    background: Colors.white,
                    foreground: const Color(0xFF1D4ED8),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _HeroPill(
                icon: Icons.credit_card_rounded,
                label: 'رقم البطاقة: ${overview.student.studentCode}',
              ),
              _HeroPill(
                icon: Icons.school_outlined,
                label:
                    '${overview.student.stage} - ${overview.student.gradeLevel}',
              ),
              _HeroPill(
                icon: Icons.verified_user_outlined,
                label: 'اسم المستخدم: ${overview.parentUsername}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DashboardTabs extends StatelessWidget {
  const _DashboardTabs({required this.selectedTab, required this.onTabChanged});

  final _ParentDashboardTab selectedTab;
  final ValueChanged<_ParentDashboardTab> onTabChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabChip(
              title: 'النظرة العامة',
              active: selectedTab == _ParentDashboardTab.overview,
              onTap: () => onTabChanged(_ParentDashboardTab.overview),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _TabChip(
              title: 'الحركات',
              active: selectedTab == _ParentDashboardTab.transactions,
              onTap: () => onTabChanged(_ParentDashboardTab.transactions),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _TabChip(
              title: 'الإشعارات',
              active: selectedTab == _ParentDashboardTab.notifications,
              onTap: () => onTabChanged(_ParentDashboardTab.notifications),
            ),
          ),
        ],
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.overview, required this.onEditDailyLimit});

  final ParentOverview overview;
  final VoidCallback onEditDailyLimit;

  @override
  Widget build(BuildContext context) {
    final wallet = overview.wallet;
    return Column(
      key: const ValueKey('overview-tab'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _StatCard(
              title: 'الرصيد الحالي',
              value: _formatCurrency(wallet.balance),
              subtitle: 'قيمة البطاقة المتاحة الآن',
              icon: Icons.account_balance_wallet_rounded,
              accent: const Color(0xFF2563EB),
            ),
            _StatCard(
              title: 'المصروف اليوم',
              value: _formatCurrency(wallet.todaySpent),
              subtitle: 'إجمالي مشتريات هذا اليوم',
              icon: Icons.point_of_sale_rounded,
              accent: const Color(0xFFF97316),
            ),
            _StatCard(
              title: 'السقف اليومي',
              value: wallet.hasDailyLimit
                  ? _formatCurrency(wallet.dailySpendingLimit!)
                  : 'غير محدد',
              subtitle: wallet.hasDailyLimit
                  ? 'المتبقي ${_formatCurrency(wallet.remainingDailyLimit ?? 0)}'
                  : 'يمكنك تعيينه من الإعدادات السريعة',
              icon: Icons.shield_outlined,
              accent: const Color(0xFF0F766E),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _LuxuryCard(
          title: 'بطاقة الطالب',
          subtitle:
              'بطاقة رقمية مصممة للموبايل تعرض الهوية المدرسية بشكل مميز وواضح.',
          icon: Icons.credit_card_rounded,
          child: _StudentCardPanel(student: overview.student),
        ),
        const SizedBox(height: 14),
        _LuxuryCard(
          title: 'ملف الطالب',
          subtitle:
              'معلومات مرتبة عن الطالب والحالة الصحية وصلاحية البطاقة مع تحكم سريع بالسقف اليومي.',
          icon: Icons.badge_outlined,
          child: _StudentProfilePanel(
            overview: overview,
            onEditDailyLimit: onEditDailyLimit,
          ),
        ),
      ],
    );
  }
}

class _TransactionsTab extends StatelessWidget {
  const _TransactionsTab({required this.overview});

  final ParentOverview overview;

  @override
  Widget build(BuildContext context) {
    return _LuxuryCard(
      key: const ValueKey('transactions-tab'),
      title: 'آخر العمليات الشرائية والشحن',
      subtitle:
          'كل حركة على البطاقة تظهر هنا مع الرصيد قبل وبعد العملية بشكل واضح.',
      icon: Icons.receipt_long_rounded,
      child: _TransactionsPanel(transactions: overview.transactions),
    );
  }
}

class _NotificationsTab extends StatelessWidget {
  const _NotificationsTab({required this.overview});

  final ParentOverview overview;

  @override
  Widget build(BuildContext context) {
    return _LuxuryCard(
      key: const ValueKey('notifications-tab'),
      title: 'مركز الإشعارات',
      subtitle:
          'تنبيهات الشراء والشحن واستدعاء ولي الأمر في مكان واحد مرتب وجاهز للمتابعة.',
      icon: Icons.notifications_rounded,
      child: _NotificationsPanel(notifications: overview.notifications),
    );
  }
}

class _StudentCardPanel extends StatelessWidget {
  const _StudentCardPanel({required this.student});

  final ParentStudentProfile student;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF0F172A), Color(0xFF1D4ED8)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'البطاقة المدرسية',
                      style: TextStyle(
                        color: Color(0xFFDBEAFE),
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      student.fullName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.contactless_rounded,
                color: Color(0xFFBFDBFE),
                size: 34,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            student.studentCode,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 22,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _HeroPill(icon: Icons.school_rounded, label: student.stage),
              _HeroPill(icon: Icons.class_rounded, label: student.gradeLevel),
              _HeroPill(
                icon: Icons.event_available_rounded,
                label: 'صالحة حتى ${student.cardExpiryYear}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StudentProfilePanel extends StatelessWidget {
  const _StudentProfilePanel({
    required this.overview,
    required this.onEditDailyLimit,
  });

  final ParentOverview overview;
  final VoidCallback onEditDailyLimit;

  @override
  Widget build(BuildContext context) {
    final student = overview.student;
    final wallet = overview.wallet;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (student.photoUrl.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Image.network(
                student.photoUrl,
                height: 190,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        _InfoRow(label: 'اسم الطالب', value: student.fullName),
        _InfoRow(label: 'الرقم الوطني', value: student.nationalId),
        _InfoRow(label: 'المرحلة', value: student.stage),
        _InfoRow(label: 'الصف', value: student.gradeLevel),
        _InfoRow(
          label: 'الحالة الصحية',
          value: student.hasChronicDisease
              ? (student.chronicDiseaseDetails.isEmpty
                    ? 'يوجد تنبيه صحي'
                    : student.chronicDiseaseDetails)
              : 'لا يوجد مرض مزمن',
        ),
        _InfoRow(
          label: 'فصيلة الدم',
          value: student.bloodType.isEmpty ? '-' : student.bloodType,
        ),
        _InfoRow(
          label: 'آخر إصدار للبطاقة',
          value: student.cardIssuedAt == null
              ? 'لم يتم الإصدار بعد'
              : _formatDate(student.cardIssuedAt),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'إدارة السقف اليومي',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const SizedBox(height: 8),
              Text(
                wallet.hasDailyLimit
                    ? 'السقف الحالي ${_formatCurrency(wallet.dailySpendingLimit!)} والمتبقي اليوم ${_formatCurrency(wallet.remainingDailyLimit ?? 0)}.'
                    : 'لا يوجد حالياً سقف سحب يومي على البطاقة. يمكنك تحديده لحماية المصروف اليومي.',
                style: const TextStyle(color: Color(0xFF64748B), height: 1.45),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: onEditDailyLimit,
                  icon: const Icon(Icons.edit_rounded),
                  label: const Text('تعديل سقف السحب اليومي'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TransactionsPanel extends StatelessWidget {
  const _TransactionsPanel({required this.transactions});

  final List<ParentTransaction> transactions;

  @override
  Widget build(BuildContext context) {
    if (transactions.isEmpty) {
      return const _EmptyInfo(
        icon: Icons.receipt_long_outlined,
        title: 'لا توجد عمليات حتى الآن',
        subtitle: 'عند أول عملية شراء أو شحن ستظهر هنا التفاصيل كاملة.',
      );
    }

    return Column(
      children: transactions
          .map(
            (tx) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: tx.isPurchase
                        ? const Color(0xFFFFEDD5)
                        : const Color(0xFFDCFCE7),
                    child: Icon(
                      tx.isPurchase
                          ? Icons.shopping_bag_outlined
                          : Icons.add_card_rounded,
                      color: tx.isPurchase
                          ? const Color(0xFFC2410C)
                          : const Color(0xFF15803D),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tx.isPurchase
                              ? 'عملية شراء من المقصف'
                              : 'شحن البطاقة',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        if ((tx.note ?? '').isNotEmpty)
                          Text(
                            tx.note!,
                            style: const TextStyle(color: Color(0xFF64748B)),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          'الرصيد قبل: ${tx.balanceBefore.toStringAsFixed(2)} | بعد: ${tx.balanceAfter.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${tx.amount.toStringAsFixed(2)} د.ل',
                        style: TextStyle(
                          color: tx.isPurchase
                              ? const Color(0xFFC2410C)
                              : const Color(0xFF15803D),
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatDate(tx.createdAt),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}

class _NotificationsPanel extends StatelessWidget {
  const _NotificationsPanel({required this.notifications});

  final List<ParentNotification> notifications;

  @override
  Widget build(BuildContext context) {
    if (notifications.isEmpty) {
      return const _EmptyInfo(
        icon: Icons.notifications_none_rounded,
        title: 'لا توجد إشعارات حالياً',
        subtitle: 'أي إشعار شراء أو شحن أو استدعاء سيظهر لك هنا.',
      );
    }

    return Column(
      children: notifications
          .map(
            (notification) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: notification.isImportant
                    ? const Color(0xFFFFFBEB)
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: notification.isImportant
                      ? const Color(0xFFFDE68A)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: notification.isImportant
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFFE2E8F0),
                    child: Icon(
                      notification.isImportant
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notification.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          notification.body,
                          style: const TextStyle(
                            color: Color(0xFF475569),
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _formatDate(notification.createdAt),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}

class _LuxuryCard extends StatelessWidget {
  const _LuxuryCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(icon, color: const Color(0xFF1D4ED8)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 12.8,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 160, maxWidth: 210),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: accent.withValues(alpha: 0.12),
              child: Icon(icon, color: accent),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12.4),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.w800,
                fontSize: 20,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 12.2,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.title,
    required this.active,
    required this.onTap,
  });

  final String title;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF1D4ED8) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: active ? Colors.white : const Color(0xFF0F172A),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 124,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              style: const TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.foreground = const Color(0xFF0F172A),
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: foreground.withValues(alpha: 0.12),
              child: Icon(icon, color: foreground),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: foreground,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left_rounded, color: foreground),
          ],
        ),
      ),
    );
  }
}

class _CircleActionButton extends StatelessWidget {
  const _CircleActionButton({
    required this.icon,
    required this.onPressed,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Icon(icon, color: foreground),
      ),
    );
  }
}

class _EmptyInfo extends StatelessWidget {
  const _EmptyInfo({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: const Color(0xFFE2E8F0),
            child: Icon(icon, color: const Color(0xFF334155)),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF64748B), height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _LoadingOverlay extends StatelessWidget {
  const _LoadingOverlay();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0x660F172A),
      alignment: Alignment.center,
      child: Container(
        width: 180,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text(
              'جاري تحديث البيانات...',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatCurrency(double value) => '${value.toStringAsFixed(2)} د.ل';

String _formatDate(DateTime? value) {
  if (value == null) return '-';
  final local = value.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  final year = local.year.toString();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$day/$month/$year - $hour:$minute';
}
