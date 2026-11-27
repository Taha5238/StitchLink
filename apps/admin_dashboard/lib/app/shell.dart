/// The dashboard frame: burgundy top bar and sidebar that adapt to the window width.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../domain/admin_api.dart';
import '../domain/entities.dart';
import '../presentation/view_models.dart';
import '../presentation/widgets/common.dart';
import 'navigation.dart';

const _sidebarWidth = 224.0;
const _railWidth = 72.0;

class AdminShell extends ConsumerStatefulWidget {
  const AdminShell({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends ConsumerState<AdminShell> {
  /// The user's choice; until made, the window width decides.
  bool? _expanded;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    // Keeps the realtime channel open for as long as the dashboard is shown.
    ref.watch(realtimeProvider);
    if (user == null) return const SizedBox.shrink();
    final width = MediaQuery.sizeOf(context).width;
    final mobile = width < SlBreakpoints.tablet;
    final expanded = _expanded ?? width >= SlBreakpoints.desktop;
    final path = GoRouterState.of(context).uri.path;

    return Scaffold(
      drawer: mobile
          ? Drawer(
              backgroundColor: SlColors.primaryDark,
              child: SafeArea(
                child: Builder(
                  builder: (context) => _Sidebar(
                    user: user,
                    path: path,
                    expanded: true,
                    onSelected: () => Scaffold.of(context).closeDrawer(),
                  ),
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            Builder(
              builder: (context) => _TopBar(
                user: user,
                width: width,
                onMenu: () => mobile ? Scaffold.of(context).openDrawer() : setState(() => _expanded = !expanded),
              ),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!mobile)
                    Material(
                      color: SlColors.primaryDark,
                      child: SizedBox(
                        width: expanded ? _sidebarWidth : _railWidth,
                        child: _Sidebar(user: user, path: path, expanded: expanded),
                      ),
                    ),
                  Expanded(child: widget.child),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.user, required this.path, required this.expanded, this.onSelected});

  final SessionUser user;
  final String path;
  final bool expanded;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: ListView(
        padding: const EdgeInsets.all(SlSpace.xs),
        children: [
          for (final item in navItems)
            if (item.routeFor(user) case final route?)
              Padding(
                padding: const EdgeInsets.only(bottom: SlSpace.xxs),
                child: _tile(context, item, route),
              ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, NavItem item, String route) {
    final selected = item.matches(path);
    const white = SlColors.onPrimary;
    final tile = InkWell(
      borderRadius: BorderRadius.circular(SlRadius.medium),
      onTap: () {
        onSelected?.call();
        context.go(route);
      },
      child: Ink(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: SlSpace.sm),
        decoration: BoxDecoration(
          color: selected ? SlColors.primaryLight : null,
          borderRadius: BorderRadius.circular(SlRadius.medium),
        ),
        child: Row(
          mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
          children: [
            Icon(item.icon, color: white, size: 20, semanticLabel: expanded ? null : item.label),
            if (expanded) ...[
              const SizedBox(width: SlSpace.sm),
              Expanded(
                child: Text(
                  item.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: white, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: expanded ? tile : Tooltip(message: item.label, child: tile),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.user, required this.width, required this.onMenu});

  final SessionUser user;
  final double width;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const white = SlColors.onPrimary;
    final search = user.can('dashboard:read');
    final counts = ref.watch(queryProvider(Queries.notificationCounts()));
    final unread = counts.hasValue ? asMap(counts.value)['unread'] as int? ?? 0 : 0;
    final wide = width >= SlBreakpoints.tablet;

    return Container(
      color: SlColors.primary,
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: SlSpace.xs),
      child: IconTheme(
        data: const IconThemeData(color: white),
        child: Row(
          children: [
            IconButton(tooltip: 'Menu', color: white, onPressed: onMenu, icon: const Icon(Icons.menu)),
            if (width < 480) const SlMark(size: 26, color: white) else const SlLogo(height: 26, color: white),
            if (wide) ...[
              Container(
                width: 1,
                height: 28,
                color: white,
                margin: const EdgeInsets.symmetric(horizontal: SlSpace.sm),
              ),
              const Text(
                'Admin Panel',
                style: TextStyle(color: white, fontWeight: FontWeight.w600),
              ),
            ],
            if (wide) const SizedBox(width: SlSpace.lg),
            Expanded(
              child: search && wide
                  ? Align(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: TextField(
                          style: const TextStyle(color: SlColors.textPrimary),
                          textInputAction: TextInputAction.search,
                          decoration: const InputDecoration(
                            isDense: true,
                            filled: true,
                            fillColor: SlColors.surface,
                            hintText: 'Search anything...',
                            hintStyle: TextStyle(color: SlColors.textSecondary),
                            prefixIcon: Icon(Icons.search, color: SlColors.textSecondary),
                          ),
                          onSubmitted: (v) =>
                              context.go(Uri(path: '/search', queryParameters: {'q': v.trim()}).toString()),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            if (search && !wide)
              IconButton(
                tooltip: 'Search',
                color: white,
                onPressed: () => context.go('/search'),
                icon: const Icon(Icons.search),
              ),
            if (search && wide)
              IconButton(
                tooltip: 'Activity Center',
                color: white,
                onPressed: () => context.go('/activity'),
                icon: const Icon(Icons.history),
              ),
            IconButton(
              tooltip: unread == 0 ? 'Notifications' : '$unread unread notifications',
              color: white,
              onPressed: () => context.go('/inbox'),
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text(unread > 99 ? '99+' : '$unread'),
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
            _UserMenu(user: user, showName: wide),
          ],
        ),
      ),
    );
  }
}

class _UserMenu extends ConsumerWidget {
  const _UserMenu({required this.user, required this.showName});

  final SessionUser user;
  final bool showName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const white = SlColors.onPrimary;
    return PopupMenuButton<String>(
      tooltip: 'Account menu',
      onSelected: (value) => value == 'logout' ? showLogoutDialog(context, ref) : context.go(value),
      itemBuilder: (_) => [
        const PopupMenuItem(value: '/profile', child: Text('My Profile')),
        const PopupMenuItem(value: '/help', child: Text('Help Center')),
        if (user.can('support:read')) const PopupMenuItem(value: '/support', child: Text('Support Tickets')),
        if (user.can('dashboard:read')) const PopupMenuItem(value: '/activity', child: Text('Activity Center')),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'logout', child: Text('Logout')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: SlSpace.xs),
        child: Row(
          children: [
            PersonAvatar(user.fullName),
            if (showName) ...[
              const SizedBox(width: SlSpace.xs),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.fullName,
                    style: const TextStyle(color: white, fontWeight: FontWeight.w600),
                  ),
                  Text(user.roleName, style: const TextStyle(color: white, fontSize: 11)),
                ],
              ),
              const Icon(Icons.expand_more, color: white),
            ],
          ],
        ),
      ),
    );
  }
}

/// Screen 140.
Future<void> showLogoutDialog(BuildContext context, WidgetRef ref) async {
  var everywhere = false;
  final session = ref.read(sessionProvider.notifier);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        icon: const Icon(Icons.logout, color: SlColors.primary),
        title: const Text('Logout', textAlign: TextAlign.center),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Are you sure you want to log out?'),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('Terminate other sessions'),
                subtitle: const Text('Also sign out on every other device.'),
                value: everywhere,
                onChanged: (v) => setState(() => everywhere = v ?? false),
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Logout')),
        ],
      ),
    ),
  );
  if (confirmed ?? false) await session.signOut(everywhere: everywhere);
}
