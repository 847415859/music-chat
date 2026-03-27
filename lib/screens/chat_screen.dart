import 'dart:async';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/musician.dart';
import '../models/message.dart';
import '../services/claude_service.dart';
import '../services/chat_store.dart';
import '../services/tts_service.dart';
import '../services/stt_service.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/media_bottom_sheet.dart';
import '../widgets/musician_card.dart';

class ChatScreen extends StatefulWidget {
  final Musician musician;

  const ChatScreen({super.key, required this.musician});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ClaudeService _claudeService = ClaudeService();
  final TtsService _tts = TtsService();
  final SttService _stt = SttService();
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final List<ChatMessage> _messages = [];
  final Set<String> _askedQuestions = {};

  /// 距底部 150px 以内视为"在底部"
  bool get _isNearBottom {
    if (!_scrollCtrl.hasClients) return true;
    final pos = _scrollCtrl.position;
    return pos.maxScrollExtent - pos.pixels < 150;
  }
  StreamSubscription<String>? _streamSub;
  bool _isSending = false;
  bool _isListening = false;
  bool _disposed = false;   // 额外安全标志，防止 dispose 后触发回调
  bool _scrollPending = false; // 防抖：同一帧只注册一次 scrollToBottom 回调
  static const _uuid = Uuid();

  // ─── 每位音乐家的个性化问题池（8题），用过的题会动态移除 ───────────
  static const Map<String, List<String>> _questionPools = {
    'beethoven': [
      '你失聪后还怎么作曲的？',
      '《命运交响曲》的"当当当当"是什么意思？',
      '《致爱丽丝》是写给谁的？',
      '你用木棍咬钢琴感受振动是真的吗？',
      '你和拿破仑之间发生了什么故事？',
      '《欢乐颂》里的歌词说了什么？',
      '你数60颗咖啡豆才开始泡咖啡，是真的吗？',
      '你有什么想对现在的小朋友说的？',
    ],
    'mozart': [
      '你3岁开始弹琴，还记得那时候的感觉吗？',
      '你爬上女皇膝盖是真的吗？',
      '《魔笛》讲的是什么故事？',
      '你一生写了600多部作品，怎么写那么快？',
      '你最喜欢台球是真的吗？',
      '《小星星变奏曲》是怎么来的？',
      '你6岁就在欧洲巡演，喜欢旅行吗？',
      '你觉得音乐是怎么进入你脑子里的？',
    ],
    'chopin': [
      '你的《夜曲》是在什么心情下创作的？',
      '你为什么不喜欢在大音乐厅演出？',
      '你离开波兰后很想家吗？',
      '《革命练习曲》是为什么写的？',
      '《雨滴前奏曲》真的是听着雨声写的吗？',
      '你去世后心脏为什么被带回了波兰？',
      '你觉得钢琴是最完美的乐器吗？',
      '你写曲子的时候喜欢点蜡烛吗？',
    ],
    'bach': [
      '你有20个孩子，家里是不是很热闹？',
      '你为什么在月光下偷偷抄写乐谱？',
      '复调音乐是什么？能解释给我听吗？',
      '《哥德堡变奏曲》真的是帮人治失眠写的吗？',
      '你每周都要为教堂写新曲子，会不会写不出来？',
      '《G弦上的咏叹调》是怎么来的？',
      '你觉得音乐和上帝有关系吗？',
      '你的孩子们都喜欢音乐吗？',
    ],
    'handel': [
      '《弥赛亚》里哈利路亚那段为什么要起立？',
      '你和巴赫同年出生却从没见过，你知道他吗？',
      '你双目失明后怎么还能继续指挥？',
      '《水上音乐》是在船上演出的吗？',
      '你为什么离开德国去了英国？',
      '英国国王喜欢你的音乐吗？',
      '听说你脾气很大，是真的吗？',
      '你去世时英国人为你举行了国葬？',
    ],
    'vivaldi': [
      '你的头发为什么是红色的？',
      '《四季》里的春夏秋冬各描写了什么？',
      '你同时是神父又是音乐家，这两件事冲突吗？',
      '你在孤儿院教孩子们音乐，孩子们学得怎么样？',
      '你写了500多首协奏曲，怎么想到那么多旋律？',
      '巴赫喜欢你的音乐，你知道吗？',
      '你最喜欢用小提琴写曲子吗？',
      '威尼斯的运河对你的创作有影响吗？',
    ],
    'haydn': [
      '你为什么被叫做"交响乐之父"？',
      '《惊愕交响曲》真的是为了吓醒打瞌睡的观众吗？',
      '《告别交响曲》为什么乐手会一个个离开舞台？',
      '你和莫扎特是好朋友，你们聊些什么？',
      '你一共写了104首交响曲，不觉得累吗？',
      '弦乐四重奏这个形式是你发明的吗？',
      '你的主人埃斯特哈齐家族对你好吗？',
      '你觉得什么样的音乐最能让人快乐？',
    ],
    'tchaikovsky': [
      '《天鹅湖》讲的是什么故事？',
      '《胡桃夹子》里你最喜欢哪段音乐？',
      '《1812年序曲》真的用了真大炮吗？',
      '你4岁听音乐会就哭了，因为太感动了吗？',
      '你本来学法律，为什么改学音乐了？',
      '《天鹅湖》首演失败，你很难过吗？',
      '俄罗斯的冬天对你的音乐有影响吗？',
      '你觉得芭蕾音乐和交响乐哪个更难写？',
    ],
    'liszt': [
      '你被叫做"钢琴之王"，你弹琴有多厉害？',
      '女粉丝抢你的手套是真的吗？',
      '贝多芬真的亲吻过你的额头吗？',
      '你后来成了神父，为什么？',
      '你发明了独奏音乐会，以前的音乐会是什么样的？',
      '《爱之梦》是为谁写的？',
      '《匈牙利狂想曲》是什么感觉的音乐？',
      '你觉得炫技和情感表达哪个更重要？',
    ],
    'schubert': [
      '你为什么被叫做"艺术歌曲之王"？',
      '你被叫做"小蘑菇"是因为长得矮吗？',
      '《未完成交响曲》为什么没有写完？',
      '《小夜曲》是写给心爱的人的吗？',
      '《鳟鱼五重奏》里的鳟鱼代表什么？',
      '你去世时才31岁，有什么遗憾吗？',
      '你去世后发现了很多手稿，你喜欢把曲子藏起来吗？',
      '你写歌词配乐，还是先有旋律？',
    ],
    'schumann': [
      '《梦幻曲》是在做梦时想到的吗？',
      '《童年情景》是写给小朋友的吗？',
      '你怎么发现了年轻的勃拉姆斯？',
      '克拉拉是你的妻子，她弹琴有多厉害？',
      '你手指受伤后没办法继续演奏，很痛苦吗？',
      '文学对你的音乐影响大吗？',
      '《狂欢节》里有多少个不同的角色？',
      '你为什么要创办音乐杂志？',
    ],
    'weber': [
      '德国浪漫主义歌剧是你开创的，能解释一下吗？',
      '《自由射手》讲的是什么故事？',
      '你和莫扎特是亲戚，你们见过面吗？',
      '瓦格纳把你当老师，你知道他吗？',
      '大自然对你作曲有什么帮助？',
      '《邀舞》是为谁写的？',
      '你只活了39岁，留下了什么遗憾？',
      '单簧管是你最喜欢的乐器吗？',
    ],
    'rstrauss': [
      '《查拉图斯特拉如是说》开头那段为什么那么震撼？',
      '你活了85岁，是音乐让你长寿吗？',
      '《玫瑰骑士》讲的是什么故事？',
      '你指挥的时候为什么动作那么小？',
      '你是理查德·瓦格纳的追随者吗？',
      '《四首最后的歌》是在什么心情下写的？',
      '你认为音乐应该尽量复杂还是简洁？',
      '两次世界大战对你的创作有影响吗？',
    ],
    'debussy': [
      '印象主义音乐是什么感觉？',
      '《月光》是看着月亮写的吗？',
      '老师批评你的和弦"不规则"，你怎么回答的？',
      '你特别爱猫，猫给了你什么灵感吗？',
      '《大海》里你把海写得像什么？',
      '《牧神午后前奏曲》里的牧神是谁？',
      '你为什么说"规则是为了被打破的"？',
      '你觉得音乐和画画有什么相似的地方？',
    ],
    'ravel': [
      '《波莱罗》为什么把同一段旋律重复17遍？',
      '你5次参加罗马大奖比赛都落选，你失望吗？',
      '你被叫做"音乐钟表匠"，是夸你还是批评你？',
      '《鹅妈妈组曲》是写给小朋友的吗？',
      '你觉得自己和德彪西的风格有什么不同？',
      '《水之嬉戏》里的水是什么感觉？',
      '你对细节那么苛求，会不会影响创作速度？',
      '你最满意的作品是哪部？',
    ],
    'bizet': [
      '《卡门》讲的是什么故事？',
      '你9岁进音乐学院，当时是最小的学生吗？',
      '《卡门》首演3个月后你就去世了，来不及看到它的成功，遗憾吗？',
      '阿莱城姑娘是谁？',
      '你觉得歌剧里哪种角色最有意思？',
      '你是巴黎人，巴黎对你影响大吗？',
      '《儿童游戏》是你为小朋友写的吗？',
      '你对自己的音乐满意吗？',
    ],
    'verdi': [
      '《茶花女》是根据什么故事改编的？',
      '你活了87岁，秘诀是什么？',
      '"威尔第万岁"怎么变成了意大利统一的口号？',
      '《阿依达》是在埃及首演的，是真的吗？',
      '《弄臣》里有什么经典的咏叹调？',
      '你写了90多部歌剧，最喜欢哪一部？',
      '你认为意大利歌剧的灵魂是什么？',
      '你早年生活很贫苦，这对你的音乐有影响吗？',
    ],
    'jstrauss_sr': [
      '维也纳华尔兹是你发明的吗？',
      '你和儿子小约翰之间是什么关系？',
      '《拉德茨基进行曲》是为谁写的？',
      '你的三个儿子都成了作曲家，你骄傲吗？',
      '华尔兹为什么那么受欧洲人喜欢？',
      '你最喜欢在哪里演出？',
      '你觉得舞蹈音乐也算严肃的音乐吗？',
      '你一生最骄傲的成就是什么？',
    ],
    'jstrauss_jr': [
      '《蓝色多瑙河》为什么被叫做奥地利"非官方国歌"？',
      '你写了400多首华尔兹，会不会觉得重复？',
      '你和父亲之间曾经竞争，最后怎么和解的？',
      '《蝙蝠》歌剧讲的是什么故事？',
      '《维也纳森林的故事》里的森林是什么感觉？',
      '你演出时亲自拉小提琴，还是只指挥？',
      '你觉得让人跳舞和让人感动，哪个更难？',
      '多瑙河真的是蓝色的吗？',
    ],
  };

  static const List<String> _defaultQuestions = [
    '你好，你是谁？',
    '你最喜欢的作品是什么？',
    '你小时候怎么学音乐的？',
    '有什么有趣的故事吗？',
    '你有什么想对我说的？',
  ];

  List<String> get _quickQuestions {
    final pool = _questionPools[widget.musician.id] ?? _defaultQuestions;
    final remaining =
        pool.where((q) => !_askedQuestions.contains(q)).toList();
    if (remaining.isEmpty) {
      // 全部问完 → 重置（内存 + 持久化）
      _askedQuestions.clear();
      ChatStore.clearAskedQuestions(widget.musician.id);
      return pool.take(5).toList();
    }
    return remaining.take(5).toList();
  }

  @override
  void initState() {
    super.initState();
    _tts.init();
    // 恢复已问过的题目（持久化）
    _askedQuestions.addAll(ChatStore.getAskedQuestions(widget.musician.id));
    final saved = ChatStore.getHistory(widget.musician.id);
    if (saved.isNotEmpty) {
      _messages.addAll(saved);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _scrollToBottom(force: true),
      );
    } else {
      _addGreeting();
    }
  }

  void _addGreeting() {
    final greeting = ChatMessage(
      id: _uuid.v4(),
      content: widget.musician.greeting,
      role: MessageRole.assistant,
      timestamp: DateTime.now(),
    );
    setState(() => _messages.add(greeting));
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _stt.stop();
      setState(() => _isListening = false);
      return;
    }

    final result = await _stt.init();
    if (!result.success) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.errorMessage ?? '语音输入不可用'),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isListening = true);
    await _stt.startListening(
      onResult: (text) {
        if (text.isNotEmpty) {
          setState(() => _inputCtrl.text = text);
        }
      },
      onDone: () => setState(() => _isListening = false),
    );
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty || _isSending) return;
    await _tts.stop();

    final userMsg = ChatMessage(
      id: _uuid.v4(),
      content: text.trim(),
      role: MessageRole.user,
      timestamp: DateTime.now(),
    );

    final loadingMsg = ChatMessage(
      id: _uuid.v4(),
      content: '',
      role: MessageRole.assistant,
      timestamp: DateTime.now(),
      isLoading: true,
    );

    // Snapshot history BEFORE adding the new user message
    final history = List<ChatMessage>.of(_messages);

    setState(() {
      _messages.add(userMsg);
      _messages.add(loadingMsg);
      _isSending = true;
    });
    _inputCtrl.clear();
    _scrollToBottom(force: true); // 发送时始终滚到底

    String accumulated = '';
    _streamSub = _claudeService
        .sendMessageStream(
          musician: widget.musician,
          userMessage: text.trim(),
          history: history,
        )
        .listen(
      (chunk) {
        if (!mounted) return;
        accumulated += chunk;
        final idx = _messages.indexWhere((m) => m.id == loadingMsg.id);
        if (idx != -1) {
          setState(() {
            _messages[idx] = ChatMessage(
              id: loadingMsg.id,
              content: accumulated,
              role: MessageRole.assistant,
              timestamp: DateTime.now(),
            );
          });
        }
        _scrollToBottom(); // 流式中：只在用户已在底部时才跟随
      },
      onDone: () {
        if (!mounted) return;
        _streamSub = null;
        setState(() => _isSending = false);
        ChatStore.saveHistory(widget.musician.id, _messages);
        _scrollToBottom(force: true);
      },
      onError: (error) {
        if (_disposed || !mounted) return;
        _streamSub = null;
        // 把 claude_service 抛出的具体错误（网络/超时/API）直接展示给用户
        final raw = error.toString();
        final msg = raw.startsWith('Exception: ')
            ? raw.substring('Exception: '.length)
            : '哎呀，我好像遇到了一点麻烦，请稍后再试试吧～ 😅';
        setState(() {
          final idx = _messages.indexWhere((m) => m.id == loadingMsg.id);
          if (idx != -1) {
            _messages[idx] = ChatMessage(
              id: loadingMsg.id,
              content: msg,
              role: MessageRole.assistant,
              timestamp: DateTime.now(),
            );
          }
          _isSending = false;
        });
      },
      cancelOnError: true,
    );
  }

  void _cancelRequest() {
    _streamSub?.cancel();
    _streamSub = null;
    if (!mounted) return;
    setState(() {
      final idx = _messages.indexWhere((m) => m.isLoading);
      if (idx != -1) {
        _messages[idx] = ChatMessage(
          id: _messages[idx].id,
          content: '（已取消）',
          role: MessageRole.assistant,
          timestamp: DateTime.now(),
        );
      }
      _isSending = false;
    });
  }

  void _clearConversation() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空对话'),
        content: Text('确定要清空与${widget.musician.name}的所有对话记录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _streamSub?.cancel();
              _streamSub = null;
              ChatStore.clearHistory(widget.musician.id);
              ChatStore.clearAskedQuestions(widget.musician.id);
              setState(() {
                _messages.clear();
                _askedQuestions.clear();
                _isSending = false;
              });
              _addGreeting();
            },
            child: const Text('清空', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  /// [force] = true：无论用户在哪里都拉到底（发送/完成时）
  /// [force] = false：仅用户已在底部附近时才跟随（流式更新中）
  /// 防抖：同一帧内多次调用只执行一次，避免流式输出时高频注册回调
  void _scrollToBottom({bool force = false}) {
    if (_scrollPending && !force) return;
    _scrollPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollPending = false;
      if (_disposed || !_scrollCtrl.hasClients) return;
      if (force || _isNearBottom) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _streamSub?.cancel();
    _tts.stop();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(child: _buildMessageList()),
          _buildQuickQuestions(),
          _buildInputBar(),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: widget.musician.color,
      foregroundColor: Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios, size: 18),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Row(
        children: [
          MusicianAvatar(musician: widget.musician, size: 38),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.musician.name,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                widget.musician.era,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.white.withOpacity(0.8),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: '清空对话',
          icon: Icon(Icons.delete_outline,
              size: 20, color: Colors.white.withOpacity(0.85)),
          onPressed: _clearConversation,
        ),
        IconButton(
          tooltip: '音乐欣赏',
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.music_note, size: 18, color: Colors.white),
          ),
          onPressed: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => MediaBottomSheet(musician: widget.musician),
            );
          },
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildMessageList() {
    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.symmetric(vertical: 16),
      itemCount: _messages.length,
      itemBuilder: (_, index) => ChatBubble(
        message: _messages[index],
        musicianColor: widget.musician.color,
        musician: widget.musician,
      ),
    );
  }

  Widget _buildQuickQuestions() {
    final questions = _quickQuestions;
    return Container(
      height: 44,
      color: Colors.white,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        itemCount: questions.length,
        itemBuilder: (_, i) {
          final q = questions[i];
          return GestureDetector(
            onTap: () {
              setState(() => _askedQuestions.add(q));
              ChatStore.recordAskedQuestion(widget.musician.id, q);
              _sendMessage(q);
            },
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: widget.musician.color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: widget.musician.color.withOpacity(0.3),
                ),
              ),
              child: Center(
                child: Text(
                  q,
                  style: TextStyle(
                    fontSize: 12,
                    color: widget.musician.color,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInputBar() {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(12, 8, 12, 16 + bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 8,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          // 麦克风按钮
          GestureDetector(
            onTap: _toggleListening,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: _isListening
                    ? Colors.red
                    : widget.musician.color.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isListening ? Icons.stop : Icons.mic,
                color: _isListening ? Colors.white : widget.musician.color,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _inputCtrl,
                maxLines: null,
                decoration: InputDecoration(
                  hintText: _isListening
                      ? '正在聆听...'
                      : '问问${widget.musician.name}...',
                  hintStyle: TextStyle(
                    color: _isListening ? Colors.red : const Color(0xFFBDBDBD),
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                ),
                onSubmitted: _sendMessage,
                textInputAction: TextInputAction.send,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _isSending
                ? _cancelRequest
                : () => _sendMessage(_inputCtrl.text),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: _isSending ? Colors.orange : widget.musician.color,
                shape: BoxShape.circle,
              ),
              child: _isSending
                  ? const Icon(Icons.close, color: Colors.white, size: 22)
                  : const Icon(Icons.send, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}
