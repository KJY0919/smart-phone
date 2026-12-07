import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

void main() => runApp(const AppSort());

const categories = ['SNS', '게임', '금융', '쇼핑', '교육', '엔터테인먼트', '교통·지도', '도구', '기타'];
const channel = MethodChannel('appsort/apps');
const endpoint = 'https://krchoi.com/gemma4/v1/chat/completions';

class PhoneApp {
  const PhoneApp(this.name, this.packageName);
  final String name;
  final String packageName;
  factory PhoneApp.fromMap(Map<dynamic, dynamic> value) =>
      PhoneApp(value['name'] as String, value['package'] as String);
}

class AppSort extends StatelessWidget {
  const AppSort({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'AppSort',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff344bd4)),
          scaffoldBackgroundColor: const Color(0xfff7f8fc),
        ),
        home: const HomeScreen(),
      );
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<PhoneApp> apps = [];
  Map<String, String> assignments = {};
  Set<String> favorites = {};
  String query = '';
  String selected = '전체';
  String status = '앱 목록을 불러오는 중…';
  bool loading = false;
  bool classifying = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    if (loading || classifying) return;
    setState(() => loading = true);
    try {
      final raw = await channel.invokeListMethod<dynamic>('listApps') ?? [];
      final saved = await channel.invokeMapMethod<dynamic, dynamic>('getState') ?? {};
      final next = raw.map((x) => PhoneApp.fromMap(x as Map)).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      final stored = <String, String>{};
      final savedAssignments = saved['assignments'];
      if (savedAssignments is Map) {
        for (final entry in savedAssignments.entries) {
          if (entry.key is String && categories.contains(entry.value)) {
            stored[entry.key as String] = entry.value as String;
          }
        }
      }
      final savedFavorites = <String>{};
      if (saved['favorites'] is List) {
        savedFavorites.addAll((saved['favorites'] as List).whereType<String>());
      }
      if (!mounted) return;
      setState(() {
        apps = next;
        assignments = stored;
        favorites = savedFavorites;
        status = '${next.length}개 앱을 찾았습니다.';
      });
      final unknown = next.where((app) => !stored.containsKey(app.packageName)).toList();
      if (unknown.isNotEmpty) await classify(unknown);
    } catch (error) {
      if (mounted) setState(() => status = '앱 목록을 불러오지 못했습니다: $error');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> save() => channel.invokeMethod('saveState', {
        'assignments': assignments,
        'favorites': favorites.toList(),
      });

  Future<void> classify(List<PhoneApp> targets) async {
    if (classifying) return;
    setState(() {
      classifying = true;
      status = '${targets.length}개 앱을 Gemma 4로 분류하는 중…';
    });
    var classified = 0;
    try {
      for (var offset = 0; offset < targets.length; offset += 20) {
        final batch = targets.skip(offset).take(20).toList();
        final result = await GemmaClassifier().classify(batch);
        for (final app in batch) {
          final category = result[app.packageName];
          if (category != null && categories.contains(category) &&
              !assignments.containsKey(app.packageName)) {
            assignments[app.packageName] = category;
            classified++;
          }
        }
        await save();
        if (mounted) setState(() {});
      }
      if (mounted) {
        setState(() => status = '$classified개 분류 완료 · 미분류 $unclassifiedCount개');
      }
    } catch (error) {
      if (mounted) {
        setState(() => status = '서버 연결 실패 · 미분류 $unclassifiedCount개 (재시도 가능)');
      }
    } finally {
      if (mounted) setState(() => classifying = false);
    }
  }

  int get unclassifiedCount =>
      apps.where((app) => !assignments.containsKey(app.packageName)).length;

  Future<void> changeCategory(PhoneApp app) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('${app.name} 분류 선택',
                  style: Theme.of(context).textTheme.titleLarge),
            ),
            for (final category in categories)
              ListTile(
                title: Text(category),
                trailing: assignments[app.packageName] == category
                    ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, category),
              ),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    setState(() => assignments[app.packageName] = chosen);
    await save();
  }

  Future<void> toggleFavorite(PhoneApp app) async {
    setState(() {
      if (!favorites.add(app.packageName)) favorites.remove(app.packageName);
    });
    await save();
  }

  Future<void> launch(PhoneApp app) async {
    try {
      await channel.invokeMethod('launchApp', {'package': app.packageName});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${app.name}을(를) 실행할 수 없습니다.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = apps.where((app) {
      final match = app.name.toLowerCase().contains(query.toLowerCase()) ||
          app.packageName.toLowerCase().contains(query.toLowerCase());
      final group = selected == '전체' ||
          (selected == '즐겨찾기' && favorites.contains(app.packageName)) ||
          (selected == '미분류' && !assignments.containsKey(app.packageName)) ||
          assignments[app.packageName] == selected;
      return match && group;
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('AppSort', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xfff7f8fc),
        actions: [
          IconButton(
            tooltip: '새로고침',
            onPressed: loading || classifying ? null : refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('내 앱을 한눈에', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              Text(status),
              const SizedBox(height: 16),
              TextField(
                decoration: InputDecoration(
                  hintText: '앱 이름 또는 패키지 검색',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
                onChanged: (value) => setState(() => query = value),
              ),
              if (unclassifiedCount > 0) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: classifying ? null : () => classify(apps.where((app) => !assignments.containsKey(app.packageName)).toList()),
                  icon: const Icon(Icons.auto_awesome),
                  label: Text('미분류 $unclassifiedCount개 다시 분류'),
                ),
              ],
            ]),
          ),
          SizedBox(
            height: 48,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              for (final category in ['전체', '즐겨찾기', ...categories, '미분류'])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(category),
                    selected: selected == category,
                    onSelected: (_) => setState(() => selected = category),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: filtered.isEmpty
                ? Center(child: Text(loading ? '불러오는 중…' : '표시할 앱이 없습니다.'))
                : ListView.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final app = filtered[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        color: Colors.white,
                        child: ListTile(
                          leading: CircleAvatar(child: Text(app.name.characters.first.toUpperCase())),
                          title: Text(app.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(assignments[app.packageName] ?? '미분류'),
                          onTap: () => launch(app),
                          onLongPress: () => changeCategory(app),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                              tooltip: '분류 변경',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => changeCategory(app),
                            ),
                            IconButton(
                              tooltip: '즐겨찾기',
                              icon: Icon(favorites.contains(app.packageName) ? Icons.star : Icons.star_border),
                              onPressed: () => toggleFavorite(app),
                            ),
                          ]),
                        ),
                      );
                    },
                  ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Text('앱 이름과 패키지명이 실습 서버로 전송됩니다. 분류 결과는 기기에 저장됩니다.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
          ),
        ]),
      ),
    );
  }
}

class GemmaClassifier {
  Future<Map<String, String>> classify(List<PhoneApp> apps) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.postUrl(Uri.parse(endpoint)).timeout(const Duration(seconds: 12));
      request.headers.contentType = ContentType.json;
      request.headers.set('Authorization', 'Bearer none');
      request.write(jsonEncode({
        'model': 'gemma4',
        'temperature': 0,
        'max_tokens': 1500,
        'messages': [
          {'role': 'system', 'content': '앱 분류기입니다. 각 package에 대해 category를 정하세요. 허용 카테고리: ${categories.join(', ')}. 반드시 JSON 객체만 출력하세요. 형식: {"패키지명":"카테고리"}. 모든 입력 패키지를 포함하세요. 알 수 없으면 기타.'},
          {'role': 'user', 'content': jsonEncode(apps.map((a) => {'package': a.packageName, 'name': a.name}).toList())},
        ],
      }));
      final response = await request.close().timeout(const Duration(seconds: 30));
      final body = await utf8.decoder.bind(response).join().timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) throw HttpException('HTTP ${response.statusCode}');
      final payload = jsonDecode(body) as Map<String, dynamic>;
      final choices = payload['choices'] as List;
      final content = (choices.first as Map)['message']['content'] as String;
      final start = content.indexOf('{');
      final end = content.lastIndexOf('}');
      if (start < 0 || end <= start) throw const FormatException('분류 JSON 없음');
      final parsed = jsonDecode(content.substring(start, end + 1)) as Map<String, dynamic>;
      return parsed.map((key, value) => MapEntry(key, value.toString()));
    } finally {
      client.close(force: true);
    }
  }
}
