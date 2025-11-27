import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:mnn_llm/mnn_llm.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final TextEditingController _pathController = TextEditingController();
  final TextEditingController _chatController = TextEditingController();

  MnnLlm? _llm;
  bool _isLoaded = false;
  bool _isGenerating = false;

  final List<Map<String, String>> _messages = [];
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    print('[Example] initState called');
    
    if (Platform.isAndroid) {
      _pathController.text = "/data/local/tmp/qwen-1.8b-int4";
    } else if (Platform.isIOS) {
      _pathController.text = "sandbox/model";
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      print('[Example] Post frame callback');
      _initModlePath();
    });
  }

  void _initModlePath() async {
    final appDocumentsDir = await getApplicationDocumentsDirectory();
    // 拼接新文件夹路径
    final modelsDir = Directory('${appDocumentsDir.path}/models');

    // 如果文件夹不存在，则创建
    if (!await modelsDir.exists()) {
      await modelsDir.create(recursive: true); // recursive: true 可以创建多层目录
    }
    _pathController.text = '${modelsDir.path}/gemma-3-1b-it-qat-q4_0-gguf-MNN';
  }


  Future<void> _loadModel() async {
    if (_pathController.text.isEmpty) return;

    if (_llm != null) {
      await _llm!.release();
    }

    setState(() {
      _messages.add({'role': 'system', 'content': 'Loading model...'});
    });

    try {
      _llm = await MnnLlm.createInstance(_pathController.text);

      setState(() {
        _isLoaded = true;
        _messages.add({'role': 'system', 'content': 'Model loaded successfully!'});
      });
    } catch (e) {
      setState(() {
        _messages.add({'role': 'error', 'content': 'Failed to load: $e'});
      });
    }
  }

  Future<void> _releaseModel() async {
    if (_llm != null) {
      await _llm!.release();
      _llm = null;
      setState(() {
        _isLoaded = false;
        _messages.add({'role': 'system', 'content': 'Model released.'});
      });
    }
  }

  Future<void> _sendMessage() async {
    if (_llm == null || _chatController.text.isEmpty || _isGenerating) return;

    final input = _chatController.text;
    _chatController.clear();

    setState(() {
      _messages.add({'role': 'user', 'content': input});
      _messages.add({'role': 'assistant', 'content': ''});
      _isGenerating = true;
    });
    _scrollToBottom();

    try {
      // print('[Example] chat: $input');
      // // Use streaming API
      // final prompt = jsonEncode({
      //   'role': 'user',
      //   'content': input,
      // });
      await for (final chunk in _llm!.chat(input)) {

        print('[Example] chunk: $chunk');
        setState(() {
          if (_messages.isNotEmpty && _messages.last['role'] == 'assistant') {
            final lastMsg = _messages.last;
            lastMsg['content'] = (lastMsg['content'] ?? '') + chunk;
          }
        });
        _scrollToBottom();
      }
    } catch (e) {
      setState(() {
        _messages.add({'role': 'error', 'content': 'Error: $e'});
      });
    } finally {
      setState(() {
        _isGenerating = false;
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: const Text('MNN LLM Example'),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                children: [
                  TextField(
                    controller: _pathController,
                    decoration: const InputDecoration(
                      labelText: 'Model Path (folder with config.json)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isLoaded ? null : _loadModel,
                          child: const Text('Load Model'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isLoaded ? _releaseModel : null,
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                          child: const Text('Release'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                itemCount: _messages.length,
                padding: const EdgeInsets.all(10),
                itemBuilder: (context, index) {
                  final msg = _messages[index];
                  final isUser = msg['role'] == 'user';
                  final isSystem = msg['role'] == 'system';
                  final isError = msg['role'] == 'error';

                  if (isSystem || isError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text(
                          msg['content'] ?? '',
                          style: TextStyle(color: isError ? Colors.red : Colors.grey),
                        ),
                      ),
                    );
                  }

                  return Align(
                    alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isUser ? Colors.blue[100] : Colors.grey[200],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.75,
                      ),
                      child: Text(msg['content'] ?? ''),
                    ),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8.0),
              color: Colors.grey[100],
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _chatController,
                      decoration: const InputDecoration(
                        hintText: 'Type a message...',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.send),
                    color: Colors.blue,
                    onPressed: _isGenerating ? null : _sendMessage,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

