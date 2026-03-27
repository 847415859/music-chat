import 'package:flutter/material.dart';
import '../models/musician.dart';
import '../services/knowledge_service.dart';
import '../services/chat_store.dart';
import '../widgets/musician_card.dart';
import 'chat_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final KnowledgeService _knowledgeService = KnowledgeService();
  final TextEditingController _searchCtrl = TextEditingController();

  List<Musician> _musicians = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String? _selectedEra; // null = 全部

  // ─── 计算属性 ────────────────────────────────────────────────────────────────
  List<String> get _eras {
    final seen = <String>{};
    final list = <String>[];
    for (final m in _musicians) {
      if (seen.add(m.era)) list.add(m.era);
    }
    return list;
  }

  List<Musician> get _filteredMusicians {
    return _musicians.where((m) {
      final q = _searchQuery.toLowerCase();
      final matchSearch = q.isEmpty ||
          m.name.contains(q) ||
          m.nationality.contains(q) ||
          m.instrument.contains(q) ||
          m.tagline.contains(q);
      final matchEra = _selectedEra == null || m.era == _selectedEra;
      return matchSearch && matchEra;
    }).toList();
  }

  // ─── 生命周期 ────────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _loadMusicians();
    _searchCtrl.addListener(() {
      setState(() => _searchQuery = _searchCtrl.text);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMusicians() async {
    try {
      final musicians = await _knowledgeService.loadAllMusicians();
      setState(() {
        _musicians = musicians;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('加载失败：$e')),
        );
      }
    }
  }

  void _openChat(Musician musician) {
    Navigator.of(context)
        .push(
          PageRouteBuilder(
            pageBuilder: (_, animation, __) => ChatScreen(musician: musician),
            transitionsBuilder: (_, animation, __, child) {
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.1),
                    end: Offset.zero,
                  ).animate(CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOut,
                  )),
                  child: child,
                ),
              );
            },
            transitionDuration: const Duration(milliseconds: 300),
          ),
        )
        .then((_) {
      // 从聊天页返回后刷新"已聊过"状态
      if (mounted) setState(() {});
    });
  }

  // ─── Build ───────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF8E1), Color(0xFFFFF3E0), Color(0xFFFFECB3)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              _buildSearchBar(),
              _buildEraFilter(),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _buildMusicianGrid(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFF1A237E).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Text('🎵', style: TextStyle(fontSize: 22)),
            ),
          ),
          const SizedBox(width: 12),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '跨越时空的对话',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A237E),
                ),
              ),
              Text(
                '与伟大音乐家面对面',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF5C6BC0),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.9),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: TextField(
          controller: _searchCtrl,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: '搜索音乐家、国籍、乐器…',
            hintStyle: TextStyle(fontSize: 13, color: Colors.grey[400]),
            prefixIcon: Icon(Icons.search, size: 18, color: Colors.grey[400]),
            suffixIcon: _searchQuery.isNotEmpty
                ? GestureDetector(
                    onTap: () {
                      _searchCtrl.clear();
                      FocusScope.of(context).unfocus();
                    },
                    child: Icon(Icons.close, size: 16, color: Colors.grey[400]),
                  )
                : null,
            border: InputBorder.none,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
        ),
      ),
    );
  }

  Widget _buildEraFilter() {
    final eras = _eras;
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          // "全部" chip
          _EraChip(
            label: '全部',
            selected: _selectedEra == null,
            onTap: () => setState(() => _selectedEra = null),
          ),
          ...eras.map(
            (era) => _EraChip(
              label: era,
              selected: _selectedEra == era,
              onTap: () => setState(
                () => _selectedEra = _selectedEra == era ? null : era,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMusicianGrid() {
    final list = _filteredMusicians;
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🔍', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 12),
            Text(
              '没有找到匹配的音乐家',
              style: TextStyle(fontSize: 15, color: Colors.grey[500]),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.builder(
        padding: const EdgeInsets.only(top: 8, bottom: 16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.82,
        ),
        itemCount: list.length,
        itemBuilder: (context, index) {
          final musician = list[index];
          return MusicianCard(
            musician: musician,
            onTap: () => _openChat(musician),
            hasChatted: ChatStore.hasHistory(musician.id),
          );
        },
      ),
    );
  }
}

// ─── 年代筛选 Chip ──────────────────────────────────────────────────────────────
class _EraChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _EraChip({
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
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF1A237E) : Colors.white.withOpacity(0.85),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? const Color(0xFF1A237E)
                : const Color(0xFF1A237E).withOpacity(0.2),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : const Color(0xFF3949AB),
            ),
          ),
        ),
      ),
    );
  }
}
