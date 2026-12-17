import 'package:flutter/material.dart';

import '../core/about_info.dart';
import '../core/store.dart';
import 'documents_screen.dart';
import 'emergency_screen.dart';
import 'overview_screen.dart';
import 'package_detail_screen.dart';
import 'packages_screen.dart';
import 'reminders_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'vault_screen.dart';
import 'widgets.dart';

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavItem(this.icon, this.activeIcon, this.label);
}

const _navItems = [
  _NavItem(Icons.dashboard_outlined, Icons.dashboard, '总览'),
  _NavItem(Icons.badge_outlined, Icons.badge, '证件库'),
  _NavItem(Icons.inventory_2_outlined, Icons.inventory_2, '材料包'),
  _NavItem(Icons.key_outlined, Icons.key, '密码库'),
  _NavItem(Icons.notifications_none_outlined, Icons.notifications, '提醒事项'),
  _NavItem(Icons.medical_services_outlined, Icons.medical_services, '应急卡'),
];

class AppShell extends StatefulWidget {
  final AppStore store;
  const AppShell({super.key, required this.store});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  bool _showSettings = false;
  String? _openPkgId;

  AppStore get store => widget.store;

  void _go(int i) {
    setState(() {
      _index = i;
      _showSettings = false;
      if (i != 2) _openPkgId = null;
    });
  }

  void _openSettings() {
    setState(() => _showSettings = true);
  }

  void _openPackage(String id) {
    setState(() {
      _index = 2;
      _showSettings = false;
      _openPkgId = id;
    });
  }

  String get _title =>
      _showSettings ? '设置与备份' : _navItems[_index].label;

  Widget _buildContent() {
    if (_showSettings) return SettingsScreen(store: store);
    switch (_index) {
      case 0:
        return OverviewScreen(
          store: store,
          onNavigate: _go,
          onOpenPackage: _openPackage,
        );
      case 1:
        return DocumentsScreen(store: store);
      case 2:
        final id = _openPkgId;
        if (id != null) {
          final pkg = store.findPackage(id);
          if (pkg != null) {
            return PackageDetailScreen(
              key: ValueKey(pkg.id),
              store: store,
              pkg: pkg,
              onBack: () => setState(() => _openPkgId = null),
              onDeleted: () {
                setState(() => _openPkgId = null);
                toastOnShell('已删除材料包');
              },
            );
          }
        }
        return PackagesScreen(store: store, onOpen: _openPackage);
      case 3:
        return VaultScreen(store: store);
      case 4:
        return RemindersScreen(store: store);
      case 5:
        return EmergencyScreen(store: store);
      default:
        return const SizedBox.shrink();
    }
  }

  void toastOnShell(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final wide = width >= 980;
    final content = KeyedSubtree(
      key: ValueKey(_showSettings ? 'settings' : '$_index-${_openPkgId ?? ''}'),
      child: _buildContent(),
    );
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            _Sidebar(
              store: store,
              index: _index,
              showSettings: _showSettings,
              onSelect: _go,
              onSettings: _openSettings,
            ),
            Expanded(
              child: ColoredBox(
                color: AppColors.bg,
                child: content,
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const Border(bottom: BorderSide(color: AppColors.line)),
        titleSpacing: 0,
        title: Row(
          children: [
            const BrandMark(size: 28),
            const SizedBox(width: 10),
            Text(_title,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink)),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _openSettings,
            icon: Icon(_showSettings ? Icons.dashboard_outlined : Icons.settings_outlined,
                size: 21),
            tooltip: _showSettings ? '返回' : '设置与备份',
          ),
        ],
      ),
      drawer: Drawer(
        backgroundColor: Colors.white,
        child: SafeArea(
          child: _Sidebar(
            store: store,
            index: _index,
            showSettings: _showSettings,
            onSelect: (i) {
              Navigator.pop(context);
              _go(i);
            },
            onSettings: () {
              Navigator.pop(context);
              _openSettings();
            },
            isDrawer: true,
          ),
        ),
      ),
      body: content,
    );
  }
}

class _Sidebar extends StatelessWidget {
  final AppStore store;
  final int index;
  final bool showSettings;
  final ValueChanged<int> onSelect;
  final VoidCallback onSettings;
  final bool isDrawer;

  const _Sidebar({
    required this.store,
    required this.index,
    required this.showSettings,
    required this.onSelect,
    required this.onSettings,
    this.isDrawer = false,
  });

  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 22, 16, 18),
          child: Row(
            children: [
              BrandMark(size: 40),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('证件档案管家',
                        style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: AppColors.ink)),
                    SizedBox(height: 2),
                    Text('离线 · 本地存储',
                        style: TextStyle(fontSize: 11.5, color: AppColors.sub)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(22, 2, 16, 8),
          child: Text('导航',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                  color: AppColors.faint)),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (var i = 0; i < _navItems.length; i++)
                _NavTile(
                  item: _navItems[i],
                  selected: !showSettings && index == i,
                  onTap: () => onSelect(i),
                  badge: i == 3 && store.vault.exists && !store.vault.unlocked,
                ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.line),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: _NavTile(
            item: const _NavItem(
                Icons.settings_outlined, Icons.settings, '设置与备份'),
            selected: showSettings,
            onTap: onSettings,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              gradient: AppColors.gradient,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.25),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(Icons.lock_outline, size: 15, color: Colors.white),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('数据只存在本机',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white)),
                      const SizedBox(height: 2),
                      Text('数据不离机 · v$kAppVersion',
                          style: TextStyle(
                              fontSize: 10.5,
                              color: Colors.white.withOpacity(0.8),
                              height: 1.4)),
                      const SizedBox(height: 3),
                      Text('作者 $kAuthorSiteLabel\n公众号：$kOfficialAccount',
                          style: TextStyle(
                              fontSize: 10,
                              color: Colors.white.withOpacity(0.75),
                              height: 1.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    if (isDrawer) return body;
    return Container(
      width: 238,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: AppColors.line)),
      ),
      child: body,
    );
  }
}

class _NavTile extends StatelessWidget {
  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;
  final bool badge;

  const _NavTile({
    required this.item,
    required this.selected,
    required this.onTap,
    this.badge = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: selected ? AppColors.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    size: 17,
                    color: selected ? Colors.white : AppColors.sub,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? AppColors.primary : const Color(0xFF475569),
                    ),
                  ),
                ),
                if (badge)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.amberSoft,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text('已锁',
                        style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.amber)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
