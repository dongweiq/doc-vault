import 'package:flutter/material.dart';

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
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.shield_outlined, size: 17, color: Colors.white),
            ),
            const SizedBox(width: 9),
            Text(_title,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink)),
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
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 16, 20),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.shield_outlined, color: Colors.white, size: 21),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('证件档案管家',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.ink)),
                    SizedBox(height: 1),
                    Text('离线 · 本地存储',
                        style: TextStyle(fontSize: 11.5, color: AppColors.sub)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 10),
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
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
          child: _NavTile(
            item: const _NavItem(
                Icons.settings_outlined, Icons.settings, '设置与备份'),
            selected: showSettings,
            onTap: onSettings,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: AppColors.soft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lock_outline, size: 15, color: AppColors.sub),
                const SizedBox(width: 7),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('数据只存在本机',
                          style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.sub)),
                      const SizedBox(height: 2),
                      Text('不联网、不同步\nv1.0.0',
                          style: TextStyle(
                              fontSize: 10.5,
                              color: AppColors.faint,
                              height: 1.45)),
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
      width: 226,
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
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? AppColors.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(
                  selected ? item.activeIcon : item.icon,
                  size: 19,
                  color: selected ? AppColors.primary : AppColors.sub,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? AppColors.primary : const Color(0xFF475569),
                    ),
                  ),
                ),
                if (badge)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.amberSoft,
                      borderRadius: BorderRadius.circular(5),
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
