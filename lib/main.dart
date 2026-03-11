import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

// --- Models ---

class DocumentAnalysis {
  final String summary;
  final List<HiddenTrick> hiddenTricks;
  final List<KeyClause> keyClauses;
  final List<String> recommendations;

  DocumentAnalysis({
    required this.summary,
    required this.hiddenTricks,
    required this.keyClauses,
    required this.recommendations,
  });

  factory DocumentAnalysis.fromJson(Map<String, dynamic> json) {
    return DocumentAnalysis(
      summary: json['summary'] ?? 'No summary available.',
      hiddenTricks: (json['hiddenTricks'] as List<dynamic>?)
              ?.map((e) => HiddenTrick.fromJson(e))
              .toList() ??
          [],
      keyClauses: (json['keyClauses'] as List<dynamic>?)
              ?.map((e) => KeyClause.fromJson(e))
              .toList() ??
          [],
      recommendations: (json['recommendations'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }
}

class HiddenTrick {
  final String title;
  final String description;
  final String severity;

  HiddenTrick(
      {required this.title, required this.description, required this.severity});

  factory HiddenTrick.fromJson(Map<String, dynamic> json) {
    return HiddenTrick(
      title: json['title'] ?? 'Unknown Risk',
      description: json['description'] ?? '',
      severity: json['severity'] ?? 'low',
    );
  }
}

class KeyClause {
  final String title;
  final String content;

  KeyClause({required this.title, required this.content});

  factory KeyClause.fromJson(Map<String, dynamic> json) {
    return KeyClause(
      title: json['title'] ?? 'Clause',
      content: json['content'] ?? '',
    );
  }
}

// --- Main ---

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Load the environment variables from the .env file
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint("Error loading .env file: $e");
  }
  runApp(const LegalGuardApp());
}

class LegalGuardApp extends StatefulWidget {
  const LegalGuardApp({super.key});

  static _LegalGuardAppState? of(BuildContext context) =>
      context.findAncestorStateOfType<_LegalGuardAppState>();

  @override
  State<LegalGuardApp> createState() => _LegalGuardAppState();
}

class _LegalGuardAppState extends State<LegalGuardApp> {
  ThemeMode _themeMode = ThemeMode.system;

  void changeTheme(ThemeMode themeMode) {
    setState(() {
      _themeMode = themeMode;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Legal Guard AI',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF059669),
          background: const Color(0xFFF5F5F4),
          surface: Colors.white,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F5F4),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF5F5F4),
          elevation: 0,
          centerTitle: true,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          color: Colors.white,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF059669),
          background: const Color(0xFF121212),
          surface: const Color(0xFF1E1E1E),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF121212),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF121212),
          elevation: 0,
          centerTitle: true,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Colors.white10),
          ),
          color: const Color(0xFF1E1E1E),
        ),
        textTheme: Typography.material2021().englishLike.copyWith(
          bodyMedium: const TextStyle(color: Colors.white70),
          titleMedium: const TextStyle(color: Colors.white),
        ).apply(bodyColor: Colors.white70, displayColor: Colors.white),
        iconTheme: const IconThemeData(color: Colors.white70),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isLoading = false;
  Uint8List? _documentBytes;
  String? _mimeType;
  String? _fileName;
  String? _error;
  
  final String _apiKey = dotenv.env['GEMINI_API_KEY'] ?? ''; 
  late final GenerativeModel _model;

  @override
  void initState() {
    super.initState();
    _model = GenerativeModel(
      model: 'gemini-2.5-flash',
      apiKey: _apiKey,
      systemInstruction: Content.system(
          "Analyze this legal document image or PDF as a consumer protection expert. Your goal is to find 'hidden tricks', unfair clauses, or predatory details the user might miss.\nFocus Areas:\nAutomatic Renewals: Difficult cancellation policies or 'gotcha' windows.\nHidden Fees: Unexpected costs, penalties, or price increase clauses.\nRights & Liability: Liability waivers, class-action bans, or signing away intellectual property.\nJurisdiction: Unusual arbitration requirements or far-away legal venues.\nVague Language: Phrases like 'at our sole discretion' that could be exploited.\nOutput Format (Strict JSON):\n{\n'summary': 'A 2-3 sentence overview of the document type and main purpose.',\n'hiddenTricks': [\n{ 'title': 'Short Name', 'description': 'Why this is a risk', 'severity': 'high/medium/low' }\n],\n'keyClauses': [\n{ 'title': 'Clause Name', 'content': 'What this actually means for the user in simple terms' }\n],\n'recommendations': ['Specific actionable step 1', 'Specific actionable step 2']\n}"),
    );
  }

  Future<void> _pickImage() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.camera);
      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _documentBytes = bytes;
          _mimeType = 'image/jpeg';
          _fileName = 'Photo Document';
          _error = null;
        });
      }
    } catch (e) {
      setState(() => _error = "Camera error: $e");
    }
  }

  Future<void> _pickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
        withData: true,
      );

      if (result != null && result.files.single.bytes != null) {
        final file = result.files.single;
        String mime = 'application/octet-stream';
        if (file.extension == 'pdf') mime = 'application/pdf';
        if (['jpg', 'jpeg'].contains(file.extension)) mime = 'image/jpeg';
        if (file.extension == 'png') mime = 'image/png';

        setState(() {
          _documentBytes = file.bytes;
          _mimeType = mime;
          _fileName = file.name;
          _error = null;
        });
      }
    } catch (e) {
      setState(() => _error = "File picker error: $e");
    }
  }

  Future<void> _analyzeDocument() async {
    if (_documentBytes == null || _mimeType == null) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final content = [Content.data(_mimeType!, _documentBytes!)];
      final response = await _model.generateContent(content);

      if (response.text == null) throw Exception("Empty response");

      // Clean JSON
      String cleanText = response.text!.replaceAll('```json', '').replaceAll('```', '').trim();
      final startIndex = cleanText.indexOf('{');
      final endIndex = cleanText.lastIndexOf('}');
      if (startIndex != -1 && endIndex != -1) {
        cleanText = cleanText.substring(startIndex, endIndex + 1);
      }

      final jsonMap = jsonDecode(cleanText);
      final analysis = DocumentAnalysis.fromJson(jsonMap);

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ResultsScreen(analysis: analysis, apiKey: _apiKey),
          ),
        );
      }
    } catch (e) {
      setState(() => _error = "Analysis failed: ${e.toString()}");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.balance, color: Color(0xFF059669)),
            const SizedBox(width: 8),
            const Text('Legal Guard AI'),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
            tooltip: 'Toggle Theme',
            onPressed: () {
              final state = LegalGuardApp.of(context)!;
              final newMode = Theme.of(context).brightness == Brightness.dark
                  ? ThemeMode.light
                  : ThemeMode.dark;
              state.changeTheme(newMode);
            },
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'About',
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const AboutPage()));
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Identify hidden risks in contracts instantly.',
              style: TextStyle(fontSize: 16),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            Row(
              children: [
                Expanded(
                  child: _ActionCard(
                    icon: Icons.camera_alt_rounded,
                    label: 'Take Photo',
                    onTap: _pickImage,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _ActionCard(
                    icon: Icons.upload_file_rounded,
                    label: 'Upload',
                    onTap: _pickFile,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            if (_error != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer)),
              ),
            Expanded(
              child: _isLoading
                  ? const HoverLensAnimation()
                  : _documentBytes != null
                      ? _buildPreview()
                      : Center(
                          child: Icon(Icons.description_outlined, size: 64, color: Theme.of(context).disabledColor),
                        ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isLoading || _documentBytes == null ? null : _analyzeDocument,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 4,
              ),
              child: const Text('Analyze Document', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreview() {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_mimeType == 'application/pdf')
             Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.picture_as_pdf, size: 64, color: Colors.red),
                const SizedBox(height: 8),
                Text(_fileName ?? 'PDF Document', style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            )
          else
            Image.memory(_documentBytes!, fit: BoxFit.cover),
          Positioned(
            top: 8,
            right: 8,
            child: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                setState(() {
                  _documentBytes = null;
                  _fileName = null;
                  _mimeType = null;
                });
              },
              style: IconButton.styleFrom(backgroundColor: Theme.of(context).cardColor),
            ),
          )
        ],
      ),
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('About ClauseGuard'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(Icons.shield_outlined, size: 64, color: primaryColor),
                const SizedBox(height: 16),
                const Text(
                  'ClauseGuard AI',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const Text(
                  'Version 1.0.0',
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 24),
                Text(
                  'Core Features',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 20),
                const _FeatureCard(
                  icon: Icons.document_scanner_outlined,
                  title: 'Smart Document Scanning',
                  subtitle: 'Powered by Gemini AI to instantly read and translate complex legal jargon into plain English.',
                  delay: 100,
                ),
                const _FeatureCard(
                  icon: Icons.speed_outlined,
                  title: 'Dynamic Risk Scoring',
                  subtitle: 'Automatically calculates a safety score out of 100 based on the severity of hidden clauses.',
                  delay: 300,
                ),
                const _FeatureCard(
                  icon: Icons.mark_email_read_outlined,
                  title: 'The Auto-Negotiator',
                  subtitle: 'Generates polite, professional emails to push back against predatory terms with one tap.',
                  delay: 500,
                ),
                const SizedBox(height: 48),
                const Text(
                  'Built by Yash with Gemini',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final int delay;

  const _FeatureCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.delay,
  });

  @override
  State<_FeatureCard> createState() => _FeatureCardState();
}

class _FeatureCardState extends State<_FeatureCard> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacity;
  late Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _opacity = Tween<double>(begin: 0.0, end: 1.0)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _offset = Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _controller.forward();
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
      opacity: _opacity,
      child: SlideTransition(
        position: _offset,
        child: Card(
          margin: const EdgeInsets.only(bottom: 16),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            leading: CircleAvatar(
              radius: 24,
              backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              child: Icon(widget.icon, color: Theme.of(context).colorScheme.primary, size: 28),
            ),
            title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: Text(widget.subtitle),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionCard({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 120,
          decoration: BoxDecoration(
            border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 32, color: const Color(0xFF059669)),
              const SizedBox(height: 12),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            ],
          ),
        ),
      ),
    );
  }
}

class HoverLensAnimation extends StatefulWidget {
  const HoverLensAnimation({super.key});

  @override
  State<HoverLensAnimation> createState() => _HoverLensAnimationState();
}

class _HoverLensAnimationState extends State<HoverLensAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();

    _animation = Tween<double>(begin: 0.0, end: 2 * math.pi).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Center(
          child: SizedBox(
            width: 200,
            height: 200,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.article_outlined,
                  size: 100,
                  color: Colors.grey.shade300,
                ),
                AnimatedBuilder(
                  animation: _animation,
                  builder: (context, child) {
                    final x = math.cos(_animation.value) * 60;
                    final y = math.sin(_animation.value) * 40;

                    return Transform.translate(
                      offset: Offset(x, y),
                      child: Container(
                        width: 65,
                        height: 65,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.deepPurple, width: 3),
                          color: Colors.deepPurple.withOpacity(0.15),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.deepPurple.withOpacity(0.3),
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Icon(Icons.search, size: 30, color: Colors.deepPurple),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          "Gemini AI is analyzing...",
          style: TextStyle(color: Colors.deepPurple, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class ResultsScreen extends StatelessWidget {
  final DocumentAnalysis analysis;
  final String apiKey;

  const ResultsScreen({super.key, required this.analysis, required this.apiKey});

  Color _getRiskColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'high': return Colors.redAccent;
      case 'medium': return Colors.amber.shade800;
      default: return Colors.blueGrey;
    }
  }

  Future<void> _draftEmail(BuildContext context, String clauseText, String explanation) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: apiKey,
      );

      final prompt =
          "You are a polite but firm consumer protection lawyer. Write a short, professional, 3-sentence email to a landlord/company asking to negotiate and amend the following clause: '$clauseText'. The issue with the clause is: '$explanation'. Keep the tone collaborative, not aggressive. Do not include a subject line.";

      final response = await model.generateContent([Content.text(prompt)]);

      if (context.mounted) {
        Navigator.pop(context); // Close loading
        if (response.text != null) {
          _showEmailResult(context, response.text!);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to generate email draft.')));
        }
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context); // Close loading
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  void _showEmailResult(BuildContext context, String text) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Negotiation Draft'),
        content: SingleChildScrollView(child: Text(text)),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('Copy to Clipboard'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: text));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied to clipboard')));
            },
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  int _calculateRiskScore() {
    int score = 100;
    for (var trick in analysis.hiddenTricks) {
      if (trick.severity.toLowerCase() == 'high') {
        score -= 20;
      } else if (trick.severity.toLowerCase() == 'medium') {
        score -= 5;
      }
    }
    return score.clamp(0, 100);
  }

  Color _getScoreColor(int score) {
    if (score >= 80) return Colors.green;
    if (score >= 50) return Colors.orange;
    return Colors.red;
  }

  Widget _buildScoreDashboard(BuildContext context) {
    final score = _calculateRiskScore();
    final color = _getScoreColor(score);
    final highRisks = analysis.hiddenTricks.where((t) => t.severity.toLowerCase() == 'high').length;
    final mediumRisks = analysis.hiddenTricks.where((t) => t.severity.toLowerCase() == 'medium').length;
    final safeClauses = analysis.keyClauses.length;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      elevation: 4,
      margin: const EdgeInsets.only(bottom: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Row(
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 80,
                  height: 80,
                  child: CircularProgressIndicator(
                    value: score / 100,
                    strokeWidth: 8,
                    backgroundColor: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                    valueColor: AlwaysStoppedAnimation<Color>(color),
                  ),
                ),
                Text(
                  score.toString(),
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color),
                ),
              ],
            ),
            const SizedBox(width: 24),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Contract Safety Score", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(children: [Icon(Icons.circle, size: 10, color: Colors.redAccent), SizedBox(width: 8), Text("$highRisks High Risk Clauses")]),
                  Row(children: [Icon(Icons.circle, size: 10, color: Colors.amber.shade800), SizedBox(width: 8), Text("$mediumRisks Medium Risk Clauses")]),
                  Row(children: [Icon(Icons.circle, size: 10, color: Colors.green), SizedBox(width: 8), Text("$safeClauses Safe Clauses")]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Analysis Results')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildScoreDashboard(context),
          _buildSummarySection(context),
          const SizedBox(height: 24),
          Text('Hidden Tricks', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 16),
          ...analysis.hiddenTricks.map((trick) => _buildRiskCard(context, trick)),
          const SizedBox(height: 24),
          _buildActionPlan(context),
          const SizedBox(height: 24),
          Text('Key Clauses', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 16),
          ...analysis.keyClauses.map((clause) => _buildClauseCard(context, clause)),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSummarySection(BuildContext context) {
    return Card(
      color: const Color(0xFF059669).withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.summarize, color: Color(0xFF059669)),
                const SizedBox(width: 8),
                Text('Document Summary', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: const Color(0xFF059669))),
              ],
            ),
            const SizedBox(height: 8),
            Text(analysis.summary, style: const TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w400)),
          ],
        ),
      ),
    );
  }

  Widget _buildRiskCard(BuildContext context, HiddenTrick trick) {
    final color = _getRiskColor(trick.severity);
    final isHighRisk = trick.severity.toLowerCase() == 'high';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: CircleAvatar(
              backgroundColor: color.withOpacity(0.1),
              child: Icon(Icons.warning_amber_rounded, color: color),
            ),
            title: Text(trick.title, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(trick.description),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      trick.severity.toUpperCase(),
                      style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isHighRisk)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _draftEmail(context, trick.title, trick.description),
                  icon: const Icon(Icons.email),
                  label: const Text('Draft Negotiation Email'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: color.withOpacity(0.1),
                    foregroundColor: color,
                    elevation: 0,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildClauseCard(BuildContext context, KeyClause clause) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        title: Text(clause.title, style: const TextStyle(fontWeight: FontWeight.w600)),
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(clause.content, style: TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color)),
          ),
        ],
      ),
    );
  }

  Widget _buildActionPlan(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1C1917), // Dark Stone
        borderRadius: BorderRadius.circular(16),
        border: isDark ? Border.all(color: Colors.white24) : null,
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Action Plan', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              IconButton(
                onPressed: () => Share.share("Action Plan:\n\n${analysis.recommendations.map((r) => "- $r").join("\n")}"),
                icon: const Icon(Icons.share, color: Colors.white),
                tooltip: 'Share',
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...analysis.recommendations.map((rec) => Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.check_circle, color: Color(0xFF059669), size: 20),
                const SizedBox(width: 12),
                Expanded(child: Text(rec, style: const TextStyle(color: Colors.white70))),
              ],
            ),
          )),
        ],
      ),
    );
  }
}
