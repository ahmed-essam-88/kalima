import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ui.dart';

const _accent = Color(0xFF34D399);

void main() => runApp(const KalimaApp());

class KalimaApp extends StatelessWidget {
  const KalimaApp({super.key});
  @override
  Widget build(BuildContext context) =>
      MaterialApp(debugShowCheckedModeBanner: false, theme: appTheme(_accent), home: const Home());
}

class Word {
  Word(this.en, this.ar, {this.ok = 0, this.tries = 0});
  String en;
  String ar;
  int ok;
  int tries;
  Map<String, dynamic> toJson() => {'e': en, 'a': ar, 'o': ok, 't': tries};
  static Word from(Map<String, dynamic> j) =>
      Word(j['e'] as String, j['a'] as String, ok: j['o'] as int, tries: j['t'] as int);
}

List<Word> seed() => [
      Word('improve', 'يحسّن'),
      Word('borrow', 'يستلف'),
      Word('deadline', 'الموعد النهائي'),
      Word('afford', 'يقدر يدفع'),
      Word('suggest', 'يقترح'),
      Word('waste', 'يهدر'),
      Word('prepare', 'يجهّز'),
      Word('compare', 'يقارن'),
      Word('notice', 'يلاحظ'),
      Word('refuse', 'يرفض'),
      Word('trust', 'يثق'),
      Word('measure', 'يقيس'),
    ];

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  bool ar = false;
  bool enToAr = true;
  List<Word> words = [];
  final rnd = Random();
  Word? current;
  List<String> options = [];
  String? picked;
  int right = 0;
  int asked = 0;
  S get s => S(ar);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('kalima.words');
    setState(() {
      ar = p.getBool('kalima.ar') ?? false;
      enToAr = p.getBool('kalima.dir') ?? true;
      words = raw == null
          ? seed()
          : (jsonDecode(raw) as List).map((e) => Word.from(e as Map<String, dynamic>)).toList();
    });
    _next();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('kalima.words', jsonEncode(words.map((w) => w.toJson()).toList()));
  }

  void _next() {
    if (words.length < 4) {
      setState(() {
        current = null;
        options = [];
        picked = null;
      });
      return;
    }
    final w = words[rnd.nextInt(words.length)];
    final pool = words.where((x) => x.en != w.en).toList()..shuffle(rnd);
    final picks = pool.take(3).map((x) => enToAr ? x.ar : x.en).toList();
    final answer = enToAr ? w.ar : w.en;
    picks.add(answer);
    picks.shuffle(rnd);
    setState(() {
      current = w;
      options = picks;
      picked = null;
    });
  }

  void _answer(String choice) {
    final w = current;
    if (w == null || picked != null) return;
    final answer = enToAr ? w.ar : w.en;
    final good = choice == answer;
    setState(() {
      picked = choice;
      asked++;
      if (good) {
        right++;
        w.ok++;
      } else {
        w.tries++;
      }
    });
    _save();
    Future.delayed(const Duration(milliseconds: 850), () {
      if (mounted) _next();
    });
  }

  Future<void> _addWord() async {
    final e = TextEditingController();
    final a = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          backgroundColor: const Color(0xFF11141F),
          title: Text(s.t('New word', 'كلمة جديدة')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: e, decoration: const InputDecoration(labelText: 'English')),
            const SizedBox(height: 10),
            TextField(controller: a, decoration: const InputDecoration(labelText: 'العربي')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('Cancel', 'إلغاء'))),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(s.t('Add', 'إضافة'))),
          ],
        ),
      ),
    );
    if (ok != true || e.text.trim().isEmpty || a.text.trim().isEmpty) return;
    setState(() => words.add(Word(e.text.trim(), a.text.trim())));
    _save();
    _next();
  }

  @override
  Widget build(BuildContext context) {
    final w = current;
    return Screen(
      title: 'KALIMA',
      accent: _accent,
      ar: ar,
      onLang: () {
        setState(() => ar = !ar);
        SharedPreferences.getInstance().then((p) => p.setBool('kalima.ar', ar));
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          Text(s.t('A word a day, kept.', 'كلمة كل يوم، محفوظة.'),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.15)),
          const SizedBox(height: 6),
          Text(
              s.t('Pick the right meaning. Words you miss come back more often.',
                  'اختار المعنى الصح. الكلمات اللي بتغلط فيها بترجع أكتر.'),
              style: const TextStyle(color: Color(0xFF9AA3B8), height: 1.5)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: _stat(s.t('Words', 'الكلمات'), '${words.length}')),
            const SizedBox(width: 10),
            Expanded(child: _stat(s.t('This run', 'الجولة دي'), '$right / $asked')),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: Solid(
                  label: enToAr ? 'English → عربي' : 'عربي → English',
                  accent: const Color(0xFF1E293B),
                  icon: Icons.swap_horiz,
                  onTap: () {
                    setState(() => enToAr = !enToAr);
                    SharedPreferences.getInstance().then((p) => p.setBool('kalima.dir', enToAr));
                    _next();
                  }),
            ),
          ]),
          const SizedBox(height: 16),
          if (w == null)
            Panel(
                child: Text(s.t('Add at least four words to start the quiz.', 'ضيف ٤ كلمات على الأقل تبدأ الاختبار.'),
                    style: const TextStyle(color: Color(0xFF9AA3B8))))
          else
            Panel(
              accent: _accent,
              pad: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Label(enToAr ? 'English → عربي' : 'عربي → English', accent: _accent),
                const SizedBox(height: 12),
                Text(enToAr ? w.en : w.ar,
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, height: 1.2)),
                const SizedBox(height: 18),
                ...options.map((o) {
                  final answer = enToAr ? w.ar : w.en;
                  final isAnswer = o == answer;
                  final chosen = picked == o;
                  Color border = Colors.white.withOpacity(0.12);
                  Color fill = Colors.white.withOpacity(0.04);
                  if (picked != null && isAnswer) {
                    border = const Color(0xFF4ADE80);
                    fill = const Color(0xFF4ADE80).withOpacity(0.16);
                  } else if (chosen) {
                    border = const Color(0xFFF87171);
                    fill = const Color(0xFFF87171).withOpacity(0.16);
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      onTap: () => _answer(o),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                            color: fill,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: border)),
                        child: Text(o, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 6),
                TextButton(onPressed: _next, child: Text(s.t('Skip', 'تخطي'))),
              ]),
            ),
          const SizedBox(height: 16),
          Solid(label: s.t('Add a word', 'ضيف كلمة'), accent: const Color(0xFF1E293B), icon: Icons.add, onTap: _addWord),
          const SizedBox(height: 20),
          Label(s.t('Your words', 'كلماتك')),
          const SizedBox(height: 10),
          ...words.map((x) {
            final m = x.tries + x.ok == 0 ? 0.0 : x.ok / (x.ok + x.tries);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                pad: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${x.en} — ${x.ar}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      SizedBox(width: 130, child: Bar(value: m, accent: _accent, height: 5)),
                    ]),
                  ),
                  Text('${(m * 100).round()}%',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF8C96AE))),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFF6E778C)),
                    onPressed: () {
                      setState(() => words.remove(x));
                      _save();
                      _next();
                    },
                  ),
                ]),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) => Panel(
        pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF8C96AE))),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        ]),
      );
}
